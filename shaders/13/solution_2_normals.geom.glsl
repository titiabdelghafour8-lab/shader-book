#version 410
uniform float time;
uniform vec2 resolution;
layout(triangles) in;
layout(line_strip, max_vertices = 10) out;
in vec3 vg_pos[];
in vec3 vg_normal[];
in vec2 vg_uv[];
flat in int vg_instance[];
out vec3 g_color;

mat4 perspective(float fovy, float aspect, float n, float f) {
    float k = 1.0 / tan(0.5 * fovy);
    return mat4(k / aspect, 0.0, 0.0, 0.0,
                0.0, k, 0.0, 0.0,
                0.0, 0.0, (f + n) / (n - f), -1.0,
                0.0, 0.0, 2.0 * f * n / (n - f), 0.0);
}
mat4 lookAt(vec3 eye, vec3 target) {
    vec3 back = normalize(eye - target);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), back));
    vec3 top = cross(back, right);
    return mat4(right.x, top.x, back.x, 0.0,
                right.y, top.y, back.y, 0.0,
                right.z, top.z, back.z, 0.0,
                -dot(right, eye), -dot(top, eye), -dot(back, eye), 1.0);
}

void main(void) {
    float a = 0.3 * time;
    mat3 turn = mat3(cos(a), 0.0, -sin(a), 0.0, 1.0, 0.0, sin(a), 0.0, cos(a));
    mat4 m = perspective(radians(45.0), resolution.x / resolution.y, 0.05, 100.0) * lookAt(vec3(0.0, 1.0, 3.0), vec3(0.0));
    // the triangle's edges: one strip of 4 corners, back to the first
    for (int k = 0; k <= 3; k++) {
        g_color = vec3(0.4, 0.5, 0.7);
        gl_Position = m * vec4(turn * vg_pos[k % 3], 1.0);
        EmitVertex();
    }
    EndPrimitive();
    // each corner's normal: a short line, yellow at its root, red at its tip
    for (int k = 0; k < 3; k++) {
        vec3 p = turn * vg_pos[k], n = turn * vg_normal[k];
        g_color = vec3(1.0, 0.9, 0.2); gl_Position = m * vec4(p, 1.0); EmitVertex();
        g_color = vec3(1.0, 0.2, 0.1); gl_Position = m * vec4(p + 0.12 * n, 1.0); EmitVertex();
        EndPrimitive();
    }
}
