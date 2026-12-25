#version 410
uniform float time;
uniform vec2 resolution;
layout(vertices = 16) out;
in vec3 vc_pos[];
out vec3 tc_cp[];
patch out int tc_kind;                       // 0: the surface, 1: a control point, 2: a line of the net
patch out int tc_a;                          // which control point(s)
patch out int tc_b;

// the 16 control points: a 4 x 4 grid, whose heights move
vec3 control(int i, int j) {
    float x = -1.5 + float(j), z = -1.5 + float(i);
    float y = 0.9 * sin(1.3 * time + 1.7 * float(i) + 2.3 * float(j)) * cos(0.7 * time + float(i * j));
    return vec3(x, y, z);
}

void main(void) {
    int id = gl_PrimitiveID;
    tc_cp[gl_InvocationID] = control(gl_InvocationID / 4, gl_InvocationID % 4);
    if (gl_InvocationID == 0) {
        float level = 16.0;
        if (id == 0) { tc_kind = 0; }
        else if (id <= 16) { tc_kind = 1; tc_a = id - 1; level = 8.0; }
        else if (id <= 40) {                 // 24 lines: 12 along the rows, 12 along the columns
            int e = id - 17;
            tc_kind = 2; level = 6.0;
            if (e < 12) { int r = e / 3, c = e % 3; tc_a = 4 * r + c; tc_b = 4 * r + c + 1; }
            else { int k = e - 12; int r = k / 4, c = k % 4; tc_a = 4 * r + c; tc_b = 4 * (r + 1) + c; }
        } else { tc_kind = 0; level = 0.0; }
        gl_TessLevelOuter[0] = gl_TessLevelOuter[1] = gl_TessLevelOuter[2] = gl_TessLevelOuter[3] = level;
        gl_TessLevelInner[0] = gl_TessLevelInner[1] = level;
    }
}
