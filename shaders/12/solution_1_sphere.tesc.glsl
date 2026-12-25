#version 410
uniform float time;
uniform vec2 resolution;
layout(vertices = 3) out;
in vec3 vc_pos[];
out vec3 tc_pos[];

// the 12 corners of an icosahedron, on the unit sphere, and its 20 triangles, counterclockwise from outside
const vec3 V[12] = vec3[12](
    vec3(0.000000, -0.525731, -0.850651),
    vec3(-0.525731, -0.850651, 0.000000),
    vec3(-0.850651, 0.000000, -0.525731),
    vec3(0.000000, -0.525731, 0.850651),
    vec3(-0.525731, 0.850651, 0.000000),
    vec3(0.850651, 0.000000, -0.525731),
    vec3(0.000000, 0.525731, -0.850651),
    vec3(0.525731, -0.850651, 0.000000),
    vec3(-0.850651, 0.000000, 0.525731),
    vec3(0.000000, 0.525731, 0.850651),
    vec3(0.525731, 0.850651, 0.000000),
    vec3(0.850651, 0.000000, 0.525731));
const ivec3 F[20] = ivec3[20](ivec3(0, 1, 2), ivec3(0, 7, 1), ivec3(0, 2, 6), ivec3(0, 6, 5), ivec3(0, 5, 7), ivec3(1, 8, 2), ivec3(1, 7, 3), ivec3(1, 3, 8), ivec3(2, 4, 6), ivec3(2, 8, 4), ivec3(3, 7, 11), ivec3(3, 9, 8), ivec3(3, 11, 9), ivec3(4, 10, 6), ivec3(4, 8, 9), ivec3(4, 9, 10), ivec3(5, 6, 10), ivec3(5, 11, 7), ivec3(5, 10, 11), ivec3(9, 11, 10));

void main(void) {
    int id = gl_PrimitiveID % 20;           // one triangle of the icosahedron per patch
    tc_pos[gl_InvocationID] = V[F[id][gl_InvocationID]];
    if (gl_InvocationID == 0) {
        float level = gl_PrimitiveID < 20 ? 1.0 + 7.0 * (0.5 - 0.5 * cos(0.5 * time)) : 0.0;
        gl_TessLevelOuter[0] = gl_TessLevelOuter[1] = gl_TessLevelOuter[2] = level;
        gl_TessLevelInner[0] = level;
    }
}
