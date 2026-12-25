#version 410
uniform float time;
uniform vec2 resolution;
layout(triangles) in;
layout(triangle_strip, max_vertices = 3) out;
in vec3 vg_pos[];
in vec3 vg_normal[];
in vec2 vg_uv[];
flat in int vg_instance[];
out vec3 g_normal;
out float g_heat;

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

float hash(float n) { return fract(sin(n) * 43758.5453); }

void main(void) {
    vec3 a = vg_pos[0], b = vg_pos[1], c = vg_pos[2];
    vec3 center = (a + b + c) / 3.0;
    vec3 n = normalize(cross(b - a, c - a));  // the face's own normal
    float t = mod(time, 6.0) - 1.0;         // each cycle: one second still, then the blast
    float r = hash(float(gl_PrimitiveIDIn)); // each triangle a little different
    float s = max(t, 0.0);
    vec3 move = n * (1.5 + 2.0 * r) * s + vec3(0.0, -1.2, 0.0) * s * s;   // flies out, then falls
    float spin = (3.0 + 6.0 * r) * s;
    vec3 axis = normalize(vec3(r - 0.5, 1.0, hash(r * 91.0) - 0.5));
    mat4 m = camera(vec3(0.0, 0.8, 5.0), vec3(0.0, -0.3, 0.0));
    vec3 corners[3] = vec3[3](a, b, c);
    for (int k = 0; k < 3; k++) {
        vec3 q = corners[k] - center;        // turn each corner around the triangle's center (Rodrigues, chapter 10)
        q = q * cos(spin) + cross(axis, q) * sin(spin) + axis * dot(axis, q) * (1.0 - cos(spin));
        vec3 p = center + q + move;
        g_normal = n * cos(spin) + cross(axis, n) * sin(spin) + axis * dot(axis, n) * (1.0 - cos(spin));
        g_heat = exp(-1.5 * s) * step(0.0, t);
        gl_Position = m * vec4(p, 1.0);
        EmitVertex();
    }
    EndPrimitive();
}
