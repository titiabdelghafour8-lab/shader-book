#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float value(int i) { return floor(1.0 + 9.0 * hash(float(i) + 7.0 * floor(time / 8.0))); }   // 16 whole numbers, new every 8 s
const vec3 NIGHT = vec3(0.05, 0.06, 0.1);
// a bar: in the box [x0, x0 + w] x [y0, y0 + h]?
float box(vec2 p, vec2 lo, vec2 hi) { return step(lo.x, p.x) * step(p.x, hi.x) * step(lo.y, p.y) * step(p.y, hi.y); }
// distance from p to the segment ab
float segment(vec2 p, vec2 a, vec2 b) { vec2 d = b - a; float t = clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0); return length(p - a - t * d); }

// prefix sums of 16 numbers, Hillis and Steele: at step k every number adds the one 2^k places to its left
void main(void) {
    vec2 p = gl_FragCoord.xy / resolution.y;
    float W = resolution.x / resolution.y, cell = W / 16.0;
    float shown = mod(time, 8.0) * 0.8;
    vec3 col = NIGHT;
    float a[16], b[16];
    for (int i = 0; i < 16; i++) a[i] = value(i);
    for (int k = 0; k <= 4; k++) {
        float y = 0.82 - 0.19 * float(k);
        int step = k > 0 ? 1 << (k - 1) : 0;
        for (int i = 0; i < 16; i++) {
            float x = (float(i) + 0.5) * cell;
            float hgt = min(0.15 * a[i] / (10.0 * float(min(1 << k, 16))), 0.16);   // scaled so each row fits
            if (float(k) <= shown) {
                vec3 c = 0.5 + 0.5 * cos(6.2832 * (float(k) / 5.0 + vec3(0.0, 0.33, 0.67)));
                col = mix(col, c, box(p, vec2(x - 0.3 * cell, y), vec2(x + 0.3 * cell, y + hgt)));
                if (k > 0) {
                    float d = segment(p, vec2(x, y + hgt), vec2(x, y + 0.19));
                    if (i >= step) d = min(d, segment(p, vec2(x, y + hgt), vec2(x - float(step) * cell, y + 0.19)));
                    col = mix(col, vec3(0.6), 1.0 - smoothstep(0.001, 0.003, d));
                }
            }
        }
        int s2 = 1 << k;                                     // the next step: add the number s2 places left
        for (int i = 0; i < 16; i++) b[i] = a[i] + (i >= s2 ? a[i - s2] : 0.0);
        for (int i = 0; i < 16; i++) a[i] = b[i];
    }
    fragColor = vec4(col, 1.0);
}
