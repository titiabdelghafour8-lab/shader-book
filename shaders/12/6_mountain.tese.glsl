#version 410
uniform float time;
uniform vec2 resolution;
layout(quads, fractional_even_spacing, cw) in;
in vec3 tc_corner[];
out vec3 te_pos;
out vec3 te_normal;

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
// the ground: ridges on ridges, each finer and lower than the one before, on a big round mountain
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float ground(vec2 xz) {
    vec2 p = 0.08 * xz;
    float h = 0.0, a = 1.0;
    for (int k = 0; k < 7; k++) {
        h += a * (1.0 - abs(2.0 * noise(p) - 1.0));         // a ridge where the noise crosses its middle
        p = mat2(1.6, 1.2, -1.2, 1.6) * p + vec2(1.7, 9.2);  // turn, double the detail
        a *= 0.45;
    }
    return 10.0 * exp(-dot(xz, xz) / 500.0) * (0.4 + 0.6 * h) + 1.5 * h - 3.0;
}
// the camera flies toward the mountain and back, a few units above the ground
vec3 eyeAt(float t) {
    vec2 xz = vec2(6.0 * sin(0.11 * t), 30.0 + 22.0 * cos(0.2 * t));
    return vec3(xz.x, max(ground(xz), 0.0) + 4.0, xz.y);
}

void main(void) {
    vec2 uv = gl_TessCoord.xy;
    vec3 p = mix(mix(tc_corner[0], tc_corner[1], uv.x), mix(tc_corner[3], tc_corner[2], uv.x), uv.y);
    p.y = ground(p.xz);
    te_pos = p;
    te_normal = vec3(0.0, 1.0, 0.0);         // the fragment shader computes the real one
    vec3 eye = eyeAt(time);
    mat4 view = lookAt(eye, vec3(0.0, 4.0, 0.0));
    mat4 proj = perspective(radians(55.0), resolution.x / resolution.y, 0.1, 300.0);
    gl_Position = proj * view * vec4(p, 1.0);
}
