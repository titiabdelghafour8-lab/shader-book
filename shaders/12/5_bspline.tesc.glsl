#version 410
uniform float time;
uniform vec2 resolution;
layout(vertices = 16) out;
in vec3 vc_pos[];
out vec3 tc_cp[];
patch out float tc_spline;                   // 0: read the 16 points as a Bezier patch, 1: as a B-spline

// a 7 x 7 grid of control points, moving like a slow sea
vec3 control(int i, int j) {
    float x = float(j) - 3.0, z = float(i) - 3.0;
    return vec3(0.75 * x, 0.6 * sin(0.9 * time + 1.3 * x) * cos(0.6 * time + 1.1 * z), 0.75 * z);
}

void main(void) {
    int id = gl_PrimitiveID % 16;            // 16 windows of 4 x 4 points, one per patch
    int i0 = id / 4, j0 = id % 4;
    tc_cp[gl_InvocationID] = control(i0 + gl_InvocationID / 4, j0 + gl_InvocationID % 4);
    if (gl_InvocationID == 0) {
        tc_spline = gl_PrimitiveID < 16 ? 0.0 : 1.0;
        float level = gl_PrimitiveID < 32 ? 16.0 : 0.0;
        gl_TessLevelOuter[0] = gl_TessLevelOuter[1] = gl_TessLevelOuter[2] = gl_TessLevelOuter[3] = level;
        gl_TessLevelInner[0] = gl_TessLevelInner[1] = level;
    }
}
