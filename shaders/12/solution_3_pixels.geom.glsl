#version 410
uniform float time;
uniform vec2 resolution;
layout(triangles) in;
layout(triangle_strip, max_vertices = 3) out;
in vec3 te_pos[];
in vec3 te_normal[];
out vec3 g_pos;
out vec3 g_normal;
out vec3 g_bary;                             // (1,0,0), (0,1,0), (0,0,1) at the corners: 0 on the edges

// passes each small triangle on unchanged, and tells each corner which one it is (chapter 13)
void main(void) {
    for (int k = 0; k < 3; k++) {
        gl_Position = gl_in[k].gl_Position;
        g_pos = te_pos[k];
        g_normal = te_normal[k];
        g_bary = vec3(k == 0, k == 1, k == 2);
        EmitVertex();
    }
    EndPrimitive();
}
