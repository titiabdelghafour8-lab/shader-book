"""Chapter 25's runner: builds a bounding volume hierarchy (BVH) for a triangle mesh, and stores it in two
PNG pictures that a fragment shader can read, as in KodeLife.

    python bvh.py model.obj out_name       any OBJ file (v and f lines; faces with more corners are cut into triangles)
    python bvh.py --teapot 32 out_name     chapter 12's teapot, each patch cut into 32 x 32 squares (65,536 triangles)
    add --check to compare 2,000 random rays against testing every triangle
    add --leaf=N to allow up to N triangles in a leaf (default 4, at most 255)

Writes out_name_nodes.png and out_name_tris.png (8 bits per channel, RGB, no alpha), and prints the box
around the model, which the shader needs. Every coordinate is stored as a 16-bit number, from 0 at the box's
lower corner to 65535 at its upper corner: 2 bytes, in the red and green of one pixel.
  a triangle: 9 pixels (x, y, z of its 3 corners)
  a node: 6 pixels (box min x, y, z, then max x, y, z); the blue of pixels 0 to 2 holds a 24-bit number,
  the blue of pixel 3 a count. Count 0: an inner node; its first child is the next node, the number is the
  second child. Count n > 0: a leaf with n triangles, starting at triangle number "number".
The last row of each picture is magenta: it tells the shader which way up the picture was loaded.
Needs numpy and Pillow.
"""
import sys, math, time
import numpy as np
from PIL import Image

LEAF = 4                 # at most this many triangles in a leaf
BINS = 16

def load_obj(path):
    vs, tris = [], []
    for line in open(path, errors='ignore'):
        p = line.split()
        if not p: continue
        if p[0] == 'v': vs.append([float(x) for x in p[1:4]])
        elif p[0] == 'f':
            idx = [int(x.split('/')[0]) for x in p[1:]]
            idx = [i - 1 if i > 0 else len(vs) + i for i in idx]
            for k in range(1, len(idx) - 1):
                tris.append([idx[0], idx[k], idx[k + 1]])
    v = np.array(vs, 'f8')
    return v[np.array(tris)]                     # (n, 3 corners, 3 coordinates)

def teapot(res):
    """Chapter 12's teapot: 32 cubic patches, each cut into res x res squares, 2 triangles each."""
    K = 0.5523
    BODY = [(0, 0), (0.4, 0), (0.8, 0), (1.15, 0), (1.38, 0.05), (1.4171, 0.35), (1.4, 0.65), (1.38, 1.0), (1.15, 1.3), (0.95, 1.4)]
    LID = [(0.95, 1.4), (0.8, 1.48), (0.5, 1.56), (0.3, 1.58), (0.12, 1.598), (0.22, 1.72), (0.2, 1.8), (0.18, 1.88), (0.08, 1.92), (0, 1.92)]
    HANDLE = [(-1.3, 1.15, 0), (-2.05, 1.25, 0), (-2.05, 0.25, 0), (-1.3, 0.35, 0)]; HANDLE_R = [0.09, 0.08, 0.08, 0.09]
    SPOUT = [(1.2, 0.45, 0), (1.8, 0.5, 0), (1.7, 1.05, 0), (2.15, 1.35, 0)]; SPOUT_R = [0.25, 0.16, 0.11, 0.08]
    def arc(q, j):
        a = math.pi / 2 * (q + (1 if j >= 2 else 0))
        e = np.array([math.cos(a), math.sin(a)]); de = np.array([-math.sin(a), math.cos(a)])
        return e + K * de if j == 1 else (e - K * de if j == 2 else e)
    def control(pid):
        cp = np.zeros((4, 4, 3))
        for i in range(4):
            for j in range(4):
                c = arc(pid % 4, j)
                if pid < 24:
                    rh = BODY[3 * (pid // 4) + i] if pid < 12 else LID[3 * ((pid - 12) // 4) + i]
                    cp[i, j] = (rh[0] * c[0], rh[1], rh[0] * c[1])
                else:
                    S, R = (HANDLE, HANDLE_R) if pid < 28 else (SPOUT, SPOUT_R)
                    s0, s1, s = np.array(S[max(i - 1, 0)]), np.array(S[min(i + 1, 3)]), np.array(S[i])
                    t = (s1 - s0) / np.linalg.norm(s1 - s0)
                    n = np.array([t[1], -t[0], 0.0])
                    cp[i, j] = s + R[i] * (c[0] * n + c[1] * np.array([0, 0, 1.0]))
        return cp
    def bern(t):
        s = 1 - t
        return np.stack([s ** 3, 3 * s * s * t, 3 * s * t * t, t ** 3], -1)
    g = np.linspace(0, 1, res + 1)
    B = bern(g)                                   # (res+1, 4)
    out = []
    for pid in range(32):
        cp = control(pid)
        P = np.einsum('vi,uj,ijk->vuk', B, B, cp)  # (v, u, 3)
        a, b, c, d = P[:-1, :-1], P[:-1, 1:], P[1:, 1:], P[1:, :-1]
        out.append(np.stack([a, c, b], -2).reshape(-1, 3, 3))   # the same winding as the tessellated patches
        out.append(np.stack([a, d, c], -2).reshape(-1, 3, 3))
    tris = np.concatenate(out)
    area = np.linalg.norm(np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0]), axis=1)
    return tris[area > 1e-12]                     # the patches' tips make empty triangles: drop them

def build(lo, hi):
    """lo, hi: (n, 3) boxes of the triangles. Returns nodes as a list and the triangle order."""
    cent = 0.5 * (lo + hi)
    order = np.arange(len(lo))
    nodes = []                                    # [boxmin, boxmax, number, count]
    depth_of_leaf = []
    stack = [(0, len(lo), -1, 0)]                 # range [a, b) of order, parent node, depth
    # depth first, left child right after its parent
    def area(mn, mx):
        d = np.maximum(mx - mn, 0)
        return 2 * (d[..., 0] * d[..., 1] + d[..., 1] * d[..., 2] + d[..., 2] * d[..., 0])
    work = [(0, len(lo), None, 0)]
    while work:
        a, b, parent_slot, depth = work.pop()
        idx = order[a:b]
        mn, mx = lo[idx].min(0), hi[idx].max(0)
        me = len(nodes)
        if parent_slot is not None:
            nodes[parent_slot][2] = me            # we are the parent's second child
        nodes.append([mn, mx, 0, 0])
        n = b - a
        split = None
        if n > LEAF:
            cmin, cmax = cent[idx].min(0), cent[idx].max(0)
            best = (np.inf, None, None)
            for ax in range(3):
                if cmax[ax] - cmin[ax] < 1e-12: continue
                k = np.minimum(((cent[idx, ax] - cmin[ax]) / (cmax[ax] - cmin[ax]) * BINS).astype(int), BINS - 1)
                cnt = np.bincount(k, minlength=BINS)
                bmin = np.full((BINS, 3), np.inf); bmax = np.full((BINS, 3), -np.inf)
                np.minimum.at(bmin, k, lo[idx]); np.maximum.at(bmax, k, hi[idx])
                lmin = np.minimum.accumulate(bmin); lmax = np.maximum.accumulate(bmax)
                rmin = np.minimum.accumulate(bmin[::-1])[::-1]; rmax = np.maximum.accumulate(bmax[::-1])[::-1]
                lc = np.cumsum(cnt); rc = n - lc
                cost = area(lmin[:-1], lmax[:-1]) * lc[:-1] + area(rmin[1:], rmax[1:]) * rc[:-1]   # surface area heuristic
                cost[(lc[:-1] == 0) | (rc[:-1] == 0)] = np.inf
                s = int(np.argmin(cost))
                if cost[s] < best[0]: best = (cost[s], ax, s)
            if best[1] is not None and best[0] < area(mn, mx) * n:   # splitting must beat a leaf
                ax, s = best[1], best[2]
                k = np.minimum(((cent[idx, ax] - cmin[ax]) / (cmax[ax] - cmin[ax]) * BINS).astype(int), BINS - 1)
                left = idx[k <= s]; right = idx[k > s]
                order[a:b] = np.concatenate([left, right])
                split = a + len(left)
            elif n > 255 or best[1] is None:      # nothing to gain, or all centers equal: split the list in half
                split = a + n // 2
        if split is None:
            nodes[me][2], nodes[me][3] = a, n
            depth_of_leaf.append(depth)
        else:
            nodes[me][3] = 0
            work.append((split, b, me, depth + 1))   # second child: built after the first, slot filled then
            work.append((a, split, None, depth + 1)) # first child: next on the stack, so it comes right after
    return nodes, order, depth_of_leaf

def pack(values, per_item, aux=None):
    """values: (n, per_item) 16-bit numbers. One pixel each: red high byte, green low byte, blue aux."""
    n = len(values)
    cols = (4096 // per_item) * per_item
    total = n * per_item
    rows = (total + cols - 1) // cols
    img = np.zeros((rows * cols, 3), np.uint8)
    flat = values.reshape(-1).astype(np.uint32)
    img[:total, 0] = flat >> 8; img[:total, 1] = flat & 255
    if aux is not None: img[:total, 2] = aux.reshape(-1)
    img = img.reshape(rows, cols, 3)
    # one more row, all magenta, at the end of the file: the shader looks for it to know whether the
    # program that loaded the picture put the file's first row at the top or at the bottom
    return np.concatenate([img, np.tile(np.array([255, 0, 255], np.uint8), (1, cols, 1))])

def main():
    global LEAF
    for a in sys.argv[1:]:
        if a.startswith('--leaf='): LEAF = int(a[7:])
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    t0 = time.time()
    if '--teapot' in sys.argv:
        tris = teapot(int(args[0])); name = args[1]
    else:
        tris = load_obj(args[0]); name = args[1]
    lo_m, hi_m = tris.reshape(-1, 3).min(0), tris.reshape(-1, 3).max(0)
    size = np.maximum(hi_m - lo_m, 1e-9)
    q = np.round((tris - lo_m) / size * 65535).astype(np.int64)        # 16-bit corners
    lo, hi = q.min(1).astype('f8'), q.max(1).astype('f8')                  # exact boxes of the stored triangles
    nodes, order, leafdepth = build(lo, hi)
    q = q[order]
    tri_img = pack(q.reshape(len(q), 9), 9)
    nv = np.array([np.concatenate([nd[0], nd[1]]) for nd in nodes]).astype(np.int64)
    aux = np.zeros((len(nodes), 6), np.uint8)
    num = np.array([nd[2] for nd in nodes], np.int64); cnt = np.array([nd[3] for nd in nodes], np.int64)
    assert num.max() < 1 << 24 and cnt.max() < 256
    aux[:, 0] = num >> 16; aux[:, 1] = (num >> 8) & 255; aux[:, 2] = num & 255; aux[:, 3] = cnt
    node_img = pack(nv, 6, aux)
    Image.fromarray(node_img).save(name + '_nodes.png'); Image.fromarray(tri_img).save(name + '_tris.png')
    leafdepth = np.array(leafdepth)
    print('%d triangles, %d nodes, %d leaves; deepest leaf %d levels, average %.1f; log2(n / %d) = %.1f; %.1f s'
          % (len(q), len(nodes), (cnt > 0).sum(), leafdepth.max(), leafdepth.mean(), LEAF, math.log2(len(q) / LEAF), time.time() - t0))
    print('const vec3 MODEL_MIN = vec3(%.6f, %.6f, %.6f), MODEL_SIZE = vec3(%.6f, %.6f, %.6f);' % (*lo_m, *size))
    print('pictures: %s %dx%d, %s %dx%d' % (name + '_nodes.png', node_img.shape[1], node_img.shape[0], name + '_tris.png', tri_img.shape[1], tri_img.shape[0]))
    if '--check' in sys.argv:
        check(nodes, q.astype('f8'), lo, hi)

def check(nodes, q, lo, hi):
    """Random rays through the model's box: the tree must find the same nearest hit as testing every triangle."""
    rng = np.random.default_rng(1)
    v0, e1, e2 = q[:, 0], q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]
    def hits(o, d, which):
        p = np.cross(d, e2[which]); det = (e1[which] * p).sum(1)
        ok = np.abs(det) > 1e-9
        inv = 1 / np.where(ok, det, 1)
        s = o - v0[which]; u = (s * p).sum(1) * inv
        qq = np.cross(s, e1[which]); v = (d * qq).sum(1) * inv; t = (e2[which] * qq).sum(1) * inv
        good = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-6)
        return np.where(good, t, np.inf)
    bad = 0; visits = []; tests = []
    for k in range(2000):
        o = rng.uniform(-20000, 85000, 3); target = rng.uniform(0, 65535, 3)
        d = target - o; d /= np.linalg.norm(d)
        brute = hits(o, d, np.arange(len(q))).min()
        best, stack, seen, tested = np.inf, [0], 0, 0
        while stack:
            i = stack.pop(); seen += 1
            mn, mx, num, cnt = nodes[i]
            with np.errstate(divide='ignore', invalid='ignore'):
                t1, t2 = (mn - o) / d, (mx - o) / d
            tn, tf = np.nanmax(np.minimum(t1, t2)), np.nanmin(np.maximum(t1, t2))
            if tn > tf or tf < 0 or tn > best: continue
            if cnt: best = min(best, hits(o, d, np.arange(num, num + cnt)).min()); tested += cnt
            else: stack += [num, i + 1]
        visits.append(seen); tests.append(tested)
        if not (best == brute or abs(best - brute) < 1e-6 * max(1, brute)): bad += 1
    print('check: %d of 2000 rays disagree; per ray: boxes opened %.0f on average (most %d), triangles tested %.0f'
          % (bad, np.mean(visits), max(visits), np.mean(tests)))

if __name__ == '__main__':
    main()
