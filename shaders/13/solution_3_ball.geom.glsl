#version 410
uniform float time;
uniform vec2 resolution;
layout(points) in;
layout(triangle_strip, max_vertices = 48) out;
in vec3 vg_pos[];
in vec3 vg_normal[];
in vec2 vg_uv[];
flat in int vg_instance[];
out vec3 g_pos;
out vec3 g_normal;
out float g_height;                          // 0 at the root, 1 at the tip; -1 for the ground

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
const float FIELD = 20.0;                    // the grid, from -1 to 1, becomes 20 m wide
const float CELL = FIELD / 64.0;             // the grid's points are this far apart

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
// the wind: gusts that roll across the field
vec2 wind(vec2 xz, float t) {
    float g = noise(0.15 * xz - vec2(1.2 * t, 0.4 * t));
    return vec2(0.9, 0.3) * (0.15 + 0.85 * g * g) + 0.08 * vec2(sin(3.0 * t + xz.x), cos(2.3 * t + xz.y));
}
// the ball rolls along a wide loop over the field
vec3 ballAt(float t) { return vec3(5.0 * sin(0.35 * t), 0.6, 2.5 * sin(0.7 * t)); }
const float BALL = 0.6;
const int BLADES = 4;                        // blades per point
const int SEGMENTS = 4;                      // pieces per blade

void main(void) {
    mat4 m0 = perspective(radians(50.0), resolution.x / resolution.y, 0.05, 100.0)
            * lookAt(vec3(0.0, 2.2, 9.0), vec3(0.0, 0.2, 0.0));
    if (vg_instance[0] == 4) {
        // a fifth instance draws the ball: each grid point becomes one small square of its surface
        vec2 g = 0.5 * vg_pos[0].xy + 0.5;   // 0 to 1
        if (g.x > 0.99 || g.y > 0.99) return;
        float roll = length(vec2(5.0 * 0.35 * cos(0.35 * time), 2.5 * 0.7 * cos(0.7 * time)));   // just to spin it
        for (int k = 0; k < 4; k++) {
            vec2 q = g + vec2(k & 1, k >> 1) / 64.0;
            float th = 3.14159 * q.y, ph = 6.2832 * q.x + 2.0 * time;
            vec3 n = vec3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph));
            g_pos = ballAt(time) + BALL * n; g_normal = n; g_height = 2.0;
            gl_Position = m0 * vec4(g_pos, 1.0);
            EmitVertex();
        }
        EndPrimitive();
        return;
    }
    // four tiles of grid points (four instances), side by side
    vec2 tile = vec2(vg_instance[0] & 1, vg_instance[0] >> 1) - 0.5;
    vec2 base = (0.5 * vg_pos[0].xy + tile) * FIELD;
    mat4 m = perspective(radians(50.0), resolution.x / resolution.y, 0.05, 100.0)
           * lookAt(vec3(0.0, 2.2, 9.0), vec3(0.0, 0.2, 0.0));
    // the ground under this point: a small square
    for (int k = 0; k < 4; k++) {
        vec2 c = base + 0.5 * CELL * (vec2(k & 1, k >> 1) * 2.0 - 1.0) * 1.02;
        g_pos = vec3(c.x, 0.0, c.y); g_normal = vec3(0.0, 1.0, 0.0); g_height = -1.0;
        gl_Position = m * vec4(g_pos, 1.0);
        EmitVertex();
    }
    EndPrimitive();
    for (int b = 0; b < BLADES; b++) {
        vec2 seed = base + vec2(float(b) * 7.3, float(b) * 3.1);
        vec2 root = base + CELL * (vec2(hash(seed), hash(seed + 1.0)) - 0.5);
        float tall = 0.35 + 0.45 * hash(seed + 2.0), width = 0.025 + 0.015 * hash(seed + 3.0);
        float face = 6.2832 * hash(seed + 4.0);
        vec3 side = vec3(cos(face), 0.0, sin(face));          // across the blade
        vec2 w = wind(root, time) * (0.6 + 0.8 * hash(seed + 5.0));
        // near the ball, the blade is pushed away from it, hard enough to lie down
        vec2 away = root - ballAt(time).xz;
        float push = 1.0 - smoothstep(0.3, 1.1, length(away));
        w = mix(w, 1.4 * normalize(away + 1e-4), push);
        for (int s = 0; s <= SEGMENTS; s++) {
            float h = float(s) / float(SEGMENTS);
            // the blade's spine bends with the wind, more and more toward the tip
            vec3 spine = vec3(root.x, 0.0, root.y) + tall * vec3(w.x * h * h, h * (1.0 - 0.3 * dot(w, w) * h), w.y * h * h);
            vec3 along = normalize(vec3(2.0 * w.x * h, 1.0 - 0.6 * dot(w, w) * h, 2.0 * w.y * h));
            vec3 n = normalize(cross(side, along));
            float halfWidth = width * (1.0 - h);                    // the blade narrows to a point
            for (int e = -1; e <= 1; e += 2) {
                g_pos = spine + float(e) * halfWidth * side; g_normal = n; g_height = h;
                gl_Position = m * vec4(g_pos, 1.0);
                EmitVertex();
            }
        }
        EndPrimitive();
    }
}
