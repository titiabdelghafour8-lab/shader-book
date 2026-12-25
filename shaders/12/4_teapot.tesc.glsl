#version 410
uniform float time;
uniform vec2 resolution;
layout(vertices = 16) out;                   // each patch becomes 16 control points
in vec3 vc_pos[];
out vec3 tc_cp[];
patch out float tc_side;                     // -1: the left teapot, 1: the right one

// the outline of the pot and of the lid, turned around the y axis: three cubic pieces each, (radius, height)
const vec2 BODY[10] = vec2[10](vec2(0.0, 0.0), vec2(0.4, 0.0), vec2(0.8, 0.0),
    vec2(1.15, 0.0), vec2(1.38, 0.05), vec2(1.4171, 0.35), vec2(1.4, 0.65),
    vec2(1.38, 1.0), vec2(1.15, 1.3), vec2(0.95, 1.4));
const vec2 LID[10] = vec2[10](vec2(0.95, 1.4), vec2(0.8, 1.48), vec2(0.5, 1.56),
    vec2(0.3, 1.58), vec2(0.12, 1.598), vec2(0.22, 1.72), vec2(0.2, 1.8),
    vec2(0.18, 1.88), vec2(0.08, 1.92), vec2(0.0, 1.92));
// the spines of the handle and the spout, in the plane z = 0, and the radius of the tube along each
const vec3 HANDLE[4] = vec3[4](vec3(-1.3, 1.15, 0.0), vec3(-2.05, 1.25, 0.0), vec3(-2.05, 0.25, 0.0), vec3(-1.3, 0.35, 0.0));
const float HANDLE_R[4] = float[4](0.09, 0.08, 0.08, 0.09);
const vec3 SPOUT[4] = vec3[4](vec3(1.2, 0.45, 0.0), vec3(1.8, 0.5, 0.0), vec3(1.7, 1.05, 0.0), vec3(2.15, 1.35, 0.0));
const float SPOUT_R[4] = float[4](0.25, 0.16, 0.11, 0.08);
const float K = 0.5523;                      // 4/3 (sqrt(2) - 1): a cubic this close to a quarter circle

// control point j of the cubic that draws a quarter q of the unit circle
vec2 arc(int q, int j) {
    float a = 1.5707963 * float(q + (j >= 2 ? 1 : 0));
    vec2 e = vec2(cos(a), sin(a)), de = vec2(-sin(a), cos(a));
    if (j == 1) return e + K * de;
    if (j == 2) return e - K * de;
    return e;
}

void main(void) {
    int id = gl_PrimitiveID % 32;            // 32 patches make one teapot; the mesh gives us more than 64
    tc_side = gl_PrimitiveID < 32 ? -1.0 : 1.0;
    int i = gl_InvocationID / 4, j = gl_InvocationID % 4;   // row i follows the outline or spine, column j goes around
    vec3 p;
    if (id < 24) {                           // turned outlines: radius times the circle, at the outline's height
        vec2 rh = id < 12 ? BODY[3 * (id / 4) + i] : LID[3 * ((id - 12) / 4) + i];
        vec2 c = arc(id % 4, j);
        p = vec3(rh.x * c.x, rh.y, rh.x * c.y);
    } else {                                 // tubes: around each spine point, in the plane across the spine
        bool handle = id < 28;
        vec3 s0 = handle ? HANDLE[max(i - 1, 0)] : SPOUT[max(i - 1, 0)];
        vec3 s1 = handle ? HANDLE[min(i + 1, 3)] : SPOUT[min(i + 1, 3)];
        vec3 s = handle ? HANDLE[i] : SPOUT[i];
        float r = handle ? HANDLE_R[i] : SPOUT_R[i];
        vec3 t = normalize(s1 - s0);         // the spine's direction near point i
        vec3 n = vec3(t.y, -t.x, 0.0);       // across it, in its plane
        vec2 c = arc(id % 4, j);
        p = s + r * (c.x * n + c.y * vec3(0.0, 0.0, 1.0));
    }
    tc_cp[gl_InvocationID] = p;
    if (gl_InvocationID == 0) {
        // how finely to cut: from 1 to 16 and back, the same for every edge
        float level = gl_PrimitiveID < 64 ? 1.0 + 15.0 * (0.5 - 0.5 * cos(0.4 * time)) : 0.0;   // 0: drop the patch
        gl_TessLevelOuter[0] = gl_TessLevelOuter[1] = gl_TessLevelOuter[2] = gl_TessLevelOuter[3] = level;
        gl_TessLevelInner[0] = gl_TessLevelInner[1] = level;
    }
}
