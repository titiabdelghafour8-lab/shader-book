#version 410
uniform float time;
uniform vec2 resolution;
layout(vertices = 4) out;
in vec3 vc_pos[];
out vec3 tc_corner[];

void main(void) {
    int id = gl_PrimitiveID;                 // 4 x 2 patches, one square unit each: one copy of the bricks
    vec2 c = vec2(float(id % 4 + (gl_InvocationID == 1 || gl_InvocationID == 2 ? 1 : 0)),
                  float(id / 4 + (gl_InvocationID >= 2 ? 1 : 0)));
    tc_corner[gl_InvocationID] = vec3(c.x - 2.0, c.y, 0.0);
    if (gl_InvocationID == 0) {
        float level = id < 8 ? 64.0 : 0.0;
        gl_TessLevelOuter[0] = gl_TessLevelOuter[1] = gl_TessLevelOuter[2] = gl_TessLevelOuter[3] = level;
        gl_TessLevelInner[0] = gl_TessLevelInner[1] = level;
    }
}
