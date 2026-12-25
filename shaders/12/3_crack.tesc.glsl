#version 410
uniform float time;
uniform vec2 resolution;
layout(vertices = 4) out;
in vec3 vc_pos[];
out vec3 tc_corner[];
const int N = 8;                             // 8 x 8 patches of ground, 2 units each

vec3 corner(int id, int k) {                 // the patch's corners, counterclockwise from (0, 0)
    int ix = id % N, iz = id / N;
    vec2 c = vec2(float(ix + (k == 1 || k == 2 ? 1 : 0)), float(iz + (k >= 2 ? 1 : 0)));
    return vec3(2.0 * c.x - float(N), 0.0, float(N) - 2.0 * c.y);
}
float levelAt(vec3 p) {                      // finer near the camera
    vec3 eye = vec3(0.0, 4.0, 11.0);
    return clamp(40.0 / distance(eye, p), 1.0, 32.0);
}

void main(void) {
    int id = gl_PrimitiveID;
    tc_corner[gl_InvocationID] = corner(id, gl_InvocationID);
    if (gl_InvocationID == 0) {
        if (id >= N * N) {
            gl_TessLevelOuter[0] = gl_TessLevelOuter[1] = gl_TessLevelOuter[2] = gl_TessLevelOuter[3] = 0.0;
            gl_TessLevelInner[0] = gl_TessLevelInner[1] = 0.0;
            return;
        }
        vec3 c0 = corner(id, 0), c1 = corner(id, 1), c2 = corner(id, 2), c3 = corner(id, 3);
        bool left = c0.x < 0.0;
        if (left) {                          // left half: one level per patch, from its center
            float l = levelAt(0.25 * (c0 + c1 + c2 + c3));
            gl_TessLevelOuter[0] = gl_TessLevelOuter[1] = gl_TessLevelOuter[2] = gl_TessLevelOuter[3] = l;
        } else {                             // right half: each edge from its own middle, which its neighbor shares
            gl_TessLevelOuter[0] = levelAt(0.5 * (c0 + c3));   // the edge u = 0
            gl_TessLevelOuter[1] = levelAt(0.5 * (c0 + c1));   // v = 0
            gl_TessLevelOuter[2] = levelAt(0.5 * (c1 + c2));   // u = 1
            gl_TessLevelOuter[3] = levelAt(0.5 * (c3 + c2));   // v = 1
        }
        gl_TessLevelInner[0] = gl_TessLevelInner[1] = levelAt(0.25 * (c0 + c1 + c2 + c3));
    }
}
