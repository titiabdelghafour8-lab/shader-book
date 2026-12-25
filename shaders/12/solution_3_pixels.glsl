#version 410
uniform float time;
uniform vec2 resolution;
in vec3 g_pos;
in vec3 g_normal;
in vec3 g_bary;
out vec4 fragColor;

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
    vec3 d3 = g_bary / fwidth(g_bary);                       // first, while all pixels run the same code
    vec2 xz = g_pos.xz;
    float e = 0.05;                          // the normal, from the ground itself, in every pixel
    vec3 n = normalize(vec3(ground(xz - vec2(e, 0.0)) - ground(xz + vec2(e, 0.0)), 2.0 * e,
                            ground(xz - vec2(0.0, e)) - ground(xz + vec2(0.0, e))));
    vec3 l = normalize(vec3(-0.6, 0.45, -0.4));
    vec3 rock = vec3(0.35, 0.3, 0.27), grass = vec3(0.18, 0.3, 0.1), snow = vec3(0.9, 0.92, 0.95);
    vec3 base = mix(rock, grass, smoothstep(0.75, 0.9, n.y) * (1.0 - smoothstep(3.0, 6.0, g_pos.y)));
    base = mix(base, snow, smoothstep(0.6, 0.8, n.y) * smoothstep(6.5, 8.0, g_pos.y));
    vec3 sky = vec3(0.45, 0.6, 0.85);
    vec3 col = base * (0.15 * sky + vec3(1.0, 0.9, 0.75) * 1.4 * max(dot(n, l), 0.0));
    vec3 eye = eyeAt(time);
    col = mix(col, sky * 0.8, 1.0 - exp(-0.012 * distance(eye, g_pos)));   // haze
    if (gl_FragCoord.x < 0.5 * resolution.x) {               // left half: the triangles
        float line = 1.0 - smoothstep(0.3, 1.2, min(min(d3.x, d3.y), d3.z));
        col = mix(col, vec3(0.0), 0.7 * line);
    }
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
