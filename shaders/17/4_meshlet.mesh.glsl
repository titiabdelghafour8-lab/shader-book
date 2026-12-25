#version 450
#extension GL_NV_mesh_shader : require
// Chapter 17: a mesh shader, OpenGL's NVIDIA version. Compiled, not run: see the chapter.
// One work group draws one meshlet: up to 64 vertices and 126 triangles of a big mesh, cut in advance.
// Its first thread tests the meshlet's normal cone; if every face faces away, the group draws nothing.
layout(local_size_x = 32) in;
layout(triangles, max_vertices = 64, max_primitives = 126) out;

struct Meshlet {
    vec4 sphere;          // center and radius of a sphere around the meshlet
    vec4 cone;            // axis, and cos(alpha) of the half angle
    uint firstVertex, vertexCount, firstTriangle, triangleCount;
};
layout(std430, binding = 0) readonly buffer Meshlets { Meshlet meshlets[]; };
layout(std430, binding = 1) readonly buffer Positions { vec4 positions[]; };
layout(std430, binding = 2) readonly buffer Indices { uint indices[]; };   // 3 small numbers per triangle, 0 to 63

uniform mat4 viewProj;
uniform vec3 eye;

layout(location = 0) out vec3 worldPos[];

void main(void) {
    uint m = gl_WorkGroupID.x, t = gl_LocalInvocationID.x;
    Meshlet ml = meshlets[m];
    vec3 D = ml.sphere.xyz - eye;
    float cosT = dot(ml.cone.xyz, D) / length(D);                  // the one dot product
    float cosA = ml.cone.w, sinA = sqrt(1.0 - cosA * cosA), sinT = sqrt(max(1.0 - cosT * cosT, 0.0));
    if (length(D) * (cosT * cosA - sinT * sinA) > ml.sphere.w) {  // every face faces away
        if (t == 0u) gl_PrimitiveCountNV = 0u;
        return;
    }
    for (uint v = t; v < ml.vertexCount; v += 32u) {
        vec4 p = positions[ml.firstVertex + v];
        worldPos[v] = p.xyz;
        gl_MeshVerticesNV[v].gl_Position = viewProj * p;
    }
    for (uint k = t; k < ml.triangleCount; k += 32u)
        for (uint j = 0u; j < 3u; j++)
            gl_PrimitiveIndicesNV[3u * k + j] = indices[3u * (ml.firstTriangle + k) + j];
    if (t == 0u) gl_PrimitiveCountNV = ml.triangleCount;
}
