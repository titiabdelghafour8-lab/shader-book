#version 410
uniform float time;
uniform vec2 resolution;
layout(vertices = 4) out;
in vec3 vc_pos[];
out vec3 tc_corner[];

void main(void) {
    const vec3 C[4] = vec3[4](vec3(-1.0, -1.0, 0.0), vec3(1.0, -1.0, 0.0), vec3(1.0, 1.0, 0.0), vec3(-1.0, 1.0, 0.0));
    tc_corner[gl_InvocationID] = C[gl_InvocationID];
    if (gl_InvocationID == 0) {
        float a = 0.5 - 0.5 * cos(0.5 * time);               // 0 to 1 and back
        bool first = gl_PrimitiveID == 0;                     // only one patch: the others get level 0
        gl_TessLevelOuter[0] = first ? 1.0 + 5.0 * a : 0.0;  // the edge u = 0, on the left
        gl_TessLevelOuter[1] = first ? 2.0 + 2.0 * a : 0.0;  // v = 0, the bottom
        gl_TessLevelOuter[2] = first ? 3.0 + 9.0 * a : 0.0;  // u = 1, the right
        gl_TessLevelOuter[3] = first ? 4.0 : 0.0;            // v = 1, the top
        gl_TessLevelInner[0] = first ? 1.0 + 7.0 * a : 0.0;  // inside, along u
        gl_TessLevelInner[1] = first ? 1.0 + 3.0 * a : 0.0;  // inside, along v
    }
}
