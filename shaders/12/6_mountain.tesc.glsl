#version 410
uniform float time;
uniform vec2 resolution;
layout(vertices = 4) out;
in vec3 vc_pos[];
out vec3 tc_corner[];
const int N = 24;                            // 24 x 24 patches, 4 units each
const float PIXELS = 1.0;                    // more: finer everywhere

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

vec3 corner(int id, int k) {
    int ix = id % N, iz = id / N;
    vec2 c = vec2(float(ix + (k == 1 || k == 2 ? 1 : 0)), float(iz + (k >= 2 ? 1 : 0)));
    vec2 xz = 4.0 * (vec2(c.x, -c.y) - vec2(0.5 * float(N), -0.5 * float(N)));
    return vec3(xz.x, ground(xz), xz.y);
}
float levelAt(vec3 a, vec3 b, vec3 eye) {    // an edge of length L at distance d: about L / d of the view
    float d = distance(eye, 0.5 * (a + b));
    return clamp(PIXELS * 160.0 * distance(a, b) / d / 4.0, 1.0, 64.0);
}

void main(void) {
    int id = gl_PrimitiveID;
    tc_corner[gl_InvocationID] = corner(id, gl_InvocationID);
    if (gl_InvocationID == 0) {
        float on = id < N * N ? 1.0 : 0.0;
        vec3 eye = eyeAt(time);
        vec3 c0 = corner(id, 0), c1 = corner(id, 1), c2 = corner(id, 2), c3 = corner(id, 3);
        gl_TessLevelOuter[0] = on * levelAt(c0, c3, eye);
        gl_TessLevelOuter[1] = on * levelAt(c0, c1, eye);
        gl_TessLevelOuter[2] = on * levelAt(c1, c2, eye);
        gl_TessLevelOuter[3] = on * levelAt(c3, c2, eye);
        gl_TessLevelInner[0] = on * max(gl_TessLevelOuter[1], gl_TessLevelOuter[3]);
        gl_TessLevelInner[1] = on * max(gl_TessLevelOuter[0], gl_TessLevelOuter[2]);
    }
}
