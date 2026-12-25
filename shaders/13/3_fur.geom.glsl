#version 410
uniform float time;
uniform vec2 resolution;
layout(triangles) in;
layout(triangle_strip, max_vertices = 48) out;
in vec3 vg_pos[];
in vec3 vg_normal[];
in vec2 vg_uv[];
flat in int vg_instance[];
out vec2 g_uv;
out vec3 g_normal;
out float g_layer;                           // 0 at the skin, 1 at the tips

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
mat4 camera(vec3 eye, vec3 target) {
    return perspective(radians(45.0), resolution.x / resolution.y, 0.05, 100.0) * lookAt(eye, target);
}

const int SHELLS = 16;
const float LENGTH = 0.18;

void main(void) {
    float a = 0.3 * time;
    mat3 turn = mat3(cos(a), 0.0, -sin(a), 0.0, 1.0, 0.0, sin(a), 0.0, cos(a));
    mat4 m = camera(vec3(0.0, 0.4, 3.4), vec3(0.0));
    vec3 wind = vec3(0.35 * sin(1.3 * time), -0.3, 0.12 * cos(0.9 * time));    // and gravity
    for (int s = 0; s < SHELLS; s++) {       // the same triangle, again and again, a little farther out
        float h = float(s) / float(SHELLS - 1);
        for (int k = 0; k < 3; k++) {
            vec3 n = turn * vg_normal[k];
            vec3 p = turn * vg_pos[k] + LENGTH * (h * n + h * h * wind);   // hairs bend more near the tip
            g_uv = vg_uv[k]; g_normal = n; g_layer = h;
            gl_Position = m * vec4(p, 1.0);
            EmitVertex();
        }
        EndPrimitive();
    }
}
