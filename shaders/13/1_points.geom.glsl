#version 410
uniform float time;
uniform vec2 resolution;
layout(points) in;
layout(triangle_strip, max_vertices = 4) out;
in vec3 vg_pos[];
in vec3 vg_normal[];
in vec2 vg_uv[];
flat in int vg_instance[];
out vec2 g_corner;                           // where we are on the little square, from -1 to 1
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
mat4 camera(vec3 eye, vec3 target) {
    return perspective(radians(45.0), resolution.x / resolution.y, 0.05, 100.0) * lookAt(eye, target);
}

void main(void) {
    float a = 0.4 * time;
    vec3 p = mat3(cos(a), 0.0, -sin(a), 0.0, 1.0, 0.0, sin(a), 0.0, cos(a)) * vg_pos[0];
    p *= 1.0 + 0.06 * sin(3.0 * vg_uv[0].y * 6.2832 - 2.0 * time);     // a wave runs over the sphere
    vec3 eye = vec3(0.0, 0.5, 3.2);
    mat4 m = camera(eye, vec3(0.0));
    // a square that faces the camera: its sides follow the camera's own right and up
    vec3 back = normalize(eye - p), right = normalize(cross(vec3(0.0, 1.0, 0.0), back)), up = cross(back, right);
    float r = 0.03;
    g_color = 0.5 + 0.5 * cos(6.2832 * (vg_uv[0].x + vec3(0.0, 0.33, 0.67)));
    for (int k = 0; k < 4; k++) {
        vec2 c = vec2(k & 1, k >> 1) * 2.0 - 1.0;          // (-1,-1), (1,-1), (-1,1), (1,1): a strip of two triangles
        g_corner = c;
        gl_Position = m * vec4(p + r * (c.x * right + c.y * up), 1.0);
        EmitVertex();
    }
    EndPrimitive();
}
