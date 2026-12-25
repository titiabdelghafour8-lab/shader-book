#version 410
uniform float time;
uniform vec2 resolution;
layout(vertices = 4) out;
in vec3 vc_pos[];
out vec3 tc_corner[];
const int N = 24;                            // 24 x 24 patches, 4 units each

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
const float TARGET = 10.0;                   // pixels per small edge

mat4 cameraMatrix() {
    mat4 view = lookAt(eyeAt(time), vec3(0.0, 4.0, 0.0));
    return perspective(radians(55.0), resolution.x / resolution.y, 0.1, 300.0) * view;
}
vec2 toPixels(vec3 p, mat4 m) {              // where p lands on the screen, in pixels
    vec4 c = m * vec4(p, 1.0);
    return (0.5 + 0.5 * c.xy / max(c.w, 0.1)) * resolution;
}
// an edge's level: its length on the screen over the length we want. Measured as a ball around the edge,
// so that it doesn't depend on which way the edge turns
float levelAt(vec3 a, vec3 b, mat4 m) {
    vec3 mid = 0.5 * (a + b);
    float r = 0.5 * distance(a, b);
    vec4 c = m * vec4(mid, 1.0);
    float px = r * resolution.y / tan(radians(27.5)) / max(c.w, 0.1);   // the ball's diameter, in pixels
    return clamp(px / TARGET, 1.0, 64.0);
}
bool outOfView(vec3 lo, vec3 hi, mat4 m) {   // all 8 corners of the patch's box beyond one side of the view
    bvec4 out1 = bvec4(true), out2 = bvec4(true);
    for (int k = 0; k < 8; k++) {
        vec3 p = vec3(k & 1, (k >> 1) & 1, (k >> 2) & 1);
        vec4 c = m * vec4(mix(lo, hi, p), 1.0);
        out1 = bvec4(out1.x && c.x < -c.w, out1.y && c.x > c.w, out1.z && c.y < -c.w, out1.w && c.y > c.w);
        out2.x = out2.x && c.w < 0.1;
    }
    return any(out1) || out2.x;
}

void main(void) {
    int id = gl_PrimitiveID;
    tc_corner[gl_InvocationID] = corner(id, gl_InvocationID);
    if (gl_InvocationID == 0) {
        float on = id < N * N ? 1.0 : 0.0;
        mat4 m = cameraMatrix();
        vec3 c0 = corner(id, 0), c1 = corner(id, 1), c2 = corner(id, 2), c3 = corner(id, 3);
        // the patch's box: its corners, and room for the ridges between them
        vec3 lo = min(min(c0, c1), min(c2, c3)) - vec3(0.0, 3.0, 0.0), hi = max(max(c0, c1), max(c2, c3)) + vec3(0.0, 3.0, 0.0);
        if (outOfView(lo, hi, m)) on = 0.0;
        gl_TessLevelOuter[0] = on * levelAt(c0, c3, m);
        gl_TessLevelOuter[1] = on * levelAt(c0, c1, m);
        gl_TessLevelOuter[2] = on * levelAt(c1, c2, m);
        gl_TessLevelOuter[3] = on * levelAt(c3, c2, m);
        gl_TessLevelInner[0] = on * max(gl_TessLevelOuter[1], gl_TessLevelOuter[3]);
        gl_TessLevelInner[1] = on * max(gl_TessLevelOuter[0], gl_TessLevelOuter[2]);
    }
}
