"""Chapter 17's small runner: a city of 16,384 buildings that decides on the GPU what to draw.

    python city.py                    opens a window (needs: pip install moderngl glfw numpy)
    python city.py --frames 300 --out pictures/  renders frames to files, with no window (needs Pillow too)
    python city.py --check            checks the culling against a full drawing of every building

Every frame: a compute shader culls the buildings and writes a draw command; the GPU draws it with
glDrawElementsIndirect; a second compute shader builds the depth pyramid for the next frame's culling.
Needs OpenGL 4.3 (compute shaders): Windows or Linux. macOS stops at OpenGL 4.1.
"""
import argparse, math, os, struct, sys, time
import numpy as np
import moderngl

HERE = os.path.dirname(os.path.abspath(__file__))
SHADERS = os.path.join(HERE, '..', 'shaders', '17')
W, H = 1024, 512
SIDE = 128                                     # 128 x 128 buildings
SPACING = 1.5

def read(name):
    return open(os.path.join(SHADERS, name)).read()

def buildings():
    rng = np.random.default_rng(17)
    i, j = np.meshgrid(np.arange(SIDE), np.arange(SIDE), indexing='ij')
    x = (i.ravel() - (SIDE - 1) / 2) * SPACING
    z = (j.ravel() - (SIDE - 1) / 2) * SPACING
    x[np.abs(x) < 0.8] = np.nan                # a wide avenue along x = 0, where the camera walks
    half = rng.uniform(0.45, 0.62, x.size)
    r = np.hypot(np.nan_to_num(x), z) / (SIDE * SPACING / 2)
    height = 0.6 + rng.lognormal(0.0, 0.6, x.size) * (3.0 * np.exp(-2.0 * r * r) + 0.6)
    keep = ~np.isnan(x)
    return np.stack([x, z, half, height], 1)[keep].astype('f4')

def box():
    v, n, idx = [], [], []
    faces = [((1, 0, 0), (0, 0, 1), (0, 1, 0)), ((-1, 0, 0), (0, 0, -1), (0, 1, 0)), ((0, 0, 1), (-1, 0, 0), (0, 1, 0)),
             ((0, 0, -1), (1, 0, 0), (0, 1, 0)), ((0, 1, 0), (1, 0, 0), (0, 0, -1))]   # no floor: nobody sees it
    for f, (nn, u, w) in enumerate(faces):
        nn, u, w = map(np.array, (nn, u, w))
        for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            p = nn + a * u + b * w
            v.append((p[0], (p[1] + 1) / 2, p[2])); n.append(nn)
        k = 4 * f
        idx += [k, k + 1, k + 2, k, k + 2, k + 3]
    data = np.hstack([np.array(v, 'f4'), np.array(n, 'f4')])
    return data, np.array(idx, 'u4')

def perspective(fovy, aspect, near, far):
    f = 1 / math.tan(fovy / 2)
    return np.array([[f / aspect, 0, 0, 0], [0, f, 0, 0], [0, 0, (far + near) / (near - far), 2 * far * near / (near - far)], [0, 0, -1, 0]], 'f8')

def ortho(l, r, b, t, n, f):
    return np.array([[2 / (r - l), 0, 0, -(r + l) / (r - l)], [0, 2 / (t - b), 0, -(t + b) / (t - b)], [0, 0, -2 / (f - n), -(f + n) / (f - n)], [0, 0, 0, 1]], 'f8')

def look_at(eye, target, up=(0, 1, 0)):
    eye, target, up = map(lambda a: np.array(a, 'f8'), (eye, target, up))
    f = target - eye; f /= np.linalg.norm(f)
    s = np.cross(f, up); s /= np.linalg.norm(s)
    u = np.cross(s, f)
    m = np.identity(4)
    m[0, :3], m[1, :3], m[2, :3] = s, u, -f
    m[:3, 3] = -m[:3, :3] @ eye
    return m

def planes(vp):
    """The six planes of the frustum, from the rows of view-projection: inside means -w <= x, y, z <= w."""
    r = vp
    ps = [r[3] + r[0], r[3] - r[0], r[3] + r[1], r[3] - r[1], r[3] + r[2], r[3] - r[2]]
    return [p / np.linalg.norm(p[:3]) for p in ps]

def camera(t):
    z = 60 - 4.0 * t                            # walks down the avenue
    eye = (0.15 * math.sin(0.3 * t), 1.0, z)
    yaw = 0.35 * math.sin(0.21 * t)
    target = (eye[0] + math.sin(yaw), 1.3, z - math.cos(yaw))
    return perspective(math.radians(60), W / H, 0.1, 300.0) @ look_at(eye, target)

def mat(m):
    return m.T.astype('f4').tobytes()           # GLSL wants columns

class City:
    def __init__(self, ctx, cull='cull.comp.glsl', two_phase=False):
        self.ctx = ctx
        self.two_phase = two_phase
        self.data = buildings()
        self.n = len(self.data)
        vbo_data, idx = box()
        self.cull = ctx.compute_shader(read('solution_3_twophase.comp.glsl' if two_phase else cull))
        self.pyr = ctx.compute_shader(read('pyramid.comp.glsl'))
        self.draw = ctx.program(vertex_shader=read('city.vert.glsl'), fragment_shader=read('city.glsl'))
        self.vao = ctx.vertex_array(self.draw, [(ctx.buffer(vbo_data), '3f 3f', 'position', 'normal')], ctx.buffer(idx))
        self.buf_buildings = ctx.buffer(self.data)
        self.buf_cmd = ctx.buffer(reserve=20)
        self.buf_visible = ctx.buffer(reserve=4 * self.n)
        self.buf_status = ctx.buffer(reserve=4 * self.n)
        self.buf_cmd2 = ctx.buffer(reserve=20)          # two phases: a second command and list
        self.buf_visible2 = ctx.buffer(reserve=4 * self.n)
        self.buf_early = ctx.buffer(reserve=4 * self.n)
        self.buf_counts = ctx.buffer(reserve=12)         # solution 2's counters
        self.color = ctx.texture((W, H), 4)
        self.depth_copy = ctx.texture((W, H), 1, dtype='f4')
        self.depth_copy.build_mipmaps(0, 1000)
        self.depth_copy.filter = (moderngl.NEAREST_MIPMAP_NEAREST, moderngl.NEAREST)
        self.levels = int(math.log2(max(W, H))) + 1
        self.fbo = ctx.framebuffer([self.color, self.depth_copy], ctx.depth_renderbuffer((W, H)))
        self.fbo.use(); ctx.clear(1, 1, 1, 1); self.fbo.clear(depth=1.0)
        self.depth_copy.write(np.ones((H, W), 'f4').tobytes())
        self.build_pyramid()

    def build_pyramid(self):
        w, h = W, H
        for k in range(self.levels - 1):
            w2, h2 = max(w // 2, 1), max(h // 2, 1)
            self.depth_copy.bind_to_image(0, read=True, write=False, level=k)
            self.depth_copy.bind_to_image(1, read=False, write=True, level=k + 1)
            self.pyr.run((w2 + 7) // 8, (h2 + 7) // 8, 1)
            self.ctx.memory_barrier()
            w, h = w2, h2

    def run_cull(self, vp, cmd, visible, occlusion=True, phase=0):
        cmd.write(struct.pack('5I', 36, 0, 0, 0, 0))
        self.buf_counts.write(struct.pack('3I', 0, 0, 0))
        for b, k in ((self.buf_buildings, 0), (cmd, 1), (visible, 2), (self.buf_status, 3), (self.buf_early, 4), (self.buf_counts, 5)):
            b.bind_to_storage_buffer(k)
        self.depth_copy.use(0)
        self.cull['viewProj'].write(mat(vp))
        self.cull['planes'].write(np.array(planes(vp), 'f4').tobytes())
        self.cull['total'] = self.n
        for name, value in (('useOcclusion', 1 if occlusion else 0), ('phase', phase)):
            if name in self.cull:   # each culling shader has only some of these
                self.cull[name] = value
        self.cull.run((self.n + 63) // 64, 1, 1)
        self.ctx.memory_barrier()

    def draw_list(self, vp, cmd, visible):
        visible.bind_to_storage_buffer(2)
        self.ctx.enable(moderngl.DEPTH_TEST | moderngl.CULL_FACE)
        self.draw['viewProj'].write(mat(vp)); self.draw['useList'] = 1; self.draw['mapMode'] = 0
        self.vao.render_indirect(cmd, moderngl.TRIANGLES, count=1)
        self.ctx.memory_barrier()

    def frame(self, vp, occlusion=True):
        ctx = self.ctx
        self.fbo.use(); ctx.viewport = (0, 0, W, H)
        if not self.two_phase:
            self.run_cull(vp, self.buf_cmd, self.buf_visible, occlusion)
        else:
            self.run_cull(vp, self.buf_cmd, self.buf_visible, phase=1)
        self.fbo.use()
        self.fbo.clear(color=(0.62, 0.72, 0.85, 1.0), depth=1.0)
        self.depth_copy.write(np.ones((H, W), 'f4').tobytes())   # the sky's depth is 1: far
        self.draw_list(vp, self.buf_cmd, self.buf_visible)
        self.build_pyramid()
        kept = struct.unpack('5I', self.buf_cmd.read())[1]
        if self.two_phase:                     # test the rest against this frame's own pyramid, and draw them too
            self.run_cull(vp, self.buf_cmd2, self.buf_visible2, phase=2)
            self.fbo.use()
            self.draw_list(vp, self.buf_cmd2, self.buf_visible2)
            self.build_pyramid()
            kept += struct.unpack('5I', self.buf_cmd2.read())[1]
        return kept

    def stats(self):
        s = np.frombuffer(self.buf_status.read(), 'u4')
        return {'outside': int((s == 0).sum()), 'hidden': int((s == 1).sum()), 'drawn': int((s == 2).sum())}

    def picture(self):
        return np.frombuffer(self.color.read(), 'u1').reshape(H, W, 4)[::-1, :, :3]

    def map(self):
        """The city from above, the middle half of it, colored by what the last frame's culling decided."""
        ctx = self.ctx
        e = SIDE * SPACING / 2 + 1               # the avenue runs left to right; the camera looks left
        vp = ortho(-e, e, -e * H / W, e * H / W, 0.1, 100) @ look_at((0, 50, 0), (0, 0, 0), (1, 0, 0))
        self.fbo.use(); ctx.clear(0.97, 0.96, 0.93, 1.0, depth=1.0)
        self.draw['viewProj'].write(mat(vp)); self.draw['useList'] = 0; self.draw['mapMode'] = 1
        self.vao.render(moderngl.TRIANGLES, instances=self.n)
        self.draw['mapMode'] = 0
        return self.picture()

def check(city, ctx, moving=False):
    """Every building that shows at least one pixel in a full drawing must be kept. With the camera still,
    the culling uses a pyramid of the same view. Moving, it uses last frame's, unless it works in two phases."""
    id_prog = ctx.program(vertex_shader=read('city.vert.glsl'), fragment_shader="""#version 430
        flat in uint state, which; in vec3 worldPos, worldNormal;
        layout(location = 0) out uint id;
        void main() { id = which + 1u; }""")
    id_vao = ctx.vertex_array(id_prog, [(city.vao.vertex_buffers if False else ctx.buffer(np.hstack([box()[0]])), '3f 3f', 'position', 'normal')], ctx.buffer(box()[1]))
    ids = ctx.texture((W, H), 1, dtype='u4')
    fbo = ctx.framebuffer([ids], ctx.depth_renderbuffer((W, H)))
    worst = 0
    times = [k * 0.25 for k in range(48)] if moving else (0.0, 3.0, 7.5, 12.0)   # moving: 15 frames a second, fast
    for t in times:
        vp = camera(t)
        for _ in range(1 if moving else 2):
            city.frame(vp)                     # still: the second frame culls with this view's own pyramid
        s = np.frombuffer(city.buf_status.read(), 'u4')
        fbo.use(); fbo.clear(depth=1.0); ids.write(np.zeros((H, W), 'u4').tobytes())
        ctx.enable(moderngl.DEPTH_TEST | moderngl.CULL_FACE)
        id_prog['viewProj'].write(mat(vp)); id_prog['useList'] = 0
        city.buf_buildings.bind_to_storage_buffer(0); city.buf_status.bind_to_storage_buffer(3)
        id_vao.render(moderngl.TRIANGLES, instances=city.n)
        seen = np.unique(np.frombuffer(ids.read(), 'u4'))
        seen = seen[seen > 0] - 1
        missed = int((s[seen] != 2).sum())
        st = city.stats()
        counts = struct.unpack('3I', city.buf_counts.read())
        if any(counts):
            print('  the GPU counted: outside %d, hidden %d, drawn %d' % counts)
        if moving and t % 3 != 0 and missed == 0:
            continue
        print('t=%5.1f  seen in full drawing %5d  kept %5d (outside %5d, hidden %5d)  seen but not kept: %d'
              % (t, len(seen), st['drawn'], st['outside'], st['hidden'], missed))
        worst = max(worst, missed)
    print('OK: nothing visible was culled' if worst == 0 else 'PROBLEM: some visible buildings were culled')

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--frames', type=int, default=0)
    ap.add_argument('--out', default='')
    ap.add_argument('--check', action='store_true')
    ap.add_argument('--no-occlusion', action='store_true')
    ap.add_argument('--moving', action='store_true', help='with --check: cull a moving camera')
    ap.add_argument('--cull', default='cull.comp.glsl', help='another culling shader, from the chapter\'s solutions')
    ap.add_argument('--two-phase', action='store_true', help='solution 3: cull in two phases')
    a = ap.parse_args()
    if a.frames or a.check:
        ctx = moderngl.create_standalone_context(require=430, backend='egl') if sys.platform.startswith('linux') else moderngl.create_standalone_context(require=430)
        city = City(ctx, a.cull, a.two_phase)
        if a.check:
            return check(city, ctx, a.moving)
        from PIL import Image
        os.makedirs(a.out or '.', exist_ok=True)
        for f in range(a.frames):
            kept = city.frame(camera(f / 60), not a.no_occlusion)
            if f % 60 == 59 or f == a.frames - 1:
                Image.fromarray(city.picture()).save(os.path.join(a.out, 'city_%04d.jpg' % f), quality=90)
                Image.fromarray(city.map()).save(os.path.join(a.out, 'map_%04d.jpg' % f), quality=90)
                print('frame', f, 'drawn', kept, 'of', city.n, city.stats())
        return
    import glfw                                # a window: untested by the book's author, see the chapter
    glfw.init()
    glfw.window_hint(glfw.CONTEXT_VERSION_MAJOR, 4); glfw.window_hint(glfw.CONTEXT_VERSION_MINOR, 3)
    glfw.window_hint(glfw.OPENGL_PROFILE, glfw.OPENGL_CORE_PROFILE)
    win = glfw.create_window(W, H, 'A city that draws what you see', None, None)
    glfw.make_context_current(win)
    ctx = moderngl.create_context()
    city = City(ctx, a.cull, a.two_phase)
    t0 = time.time()
    while not glfw.window_should_close(win):
        t = time.time() - t0
        kept = city.frame(camera(t), not a.no_occlusion)
        ctx.copy_framebuffer(ctx.screen, city.fbo)
        glfw.set_window_title(win, 'drawn %d of %d buildings' % (kept, city.n))
        glfw.swap_buffers(win); glfw.poll_events()
    glfw.terminate()

if __name__ == '__main__':
    main()
