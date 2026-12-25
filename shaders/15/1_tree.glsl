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

// 16 numbers added in pairs: 4 steps. Row k holds 16 / 2^k partial sums, drawn as bars; lines show who adds to whom
void main(void) {
    vec2 p = gl_FragCoord.xy / resolution.y;                 // y from 0 to 1
    float W = resolution.x / resolution.y;
    float shown = mod(time, 8.0) * 0.8;                      // steps uncovered so far, one every 1.25 s
    vec3 col = NIGHT;
    float sums[16];
    for (int i = 0; i < 16; i++) sums[i] = value(i);
    for (int k = 0; k <= 4; k++) {
        int n = 16 >> k;
        float y = 0.82 - 0.19 * float(k);                    // the row's base line
        float cell = W / float(n);
        for (int i = 0; i < 16; i++) {
            if (i >= n) break;
            float x = (float(i) + 0.5) * cell;
            float hgt = 0.12 * sums[i] / (10.0 * float(1 << k));  // scaled so that every row fits
            if (float(k) <= shown) {
                vec3 c = 0.5 + 0.5 * cos(6.2832 * (float(k) / 5.0 + vec3(0.0, 0.33, 0.67)));
                col = mix(col, c, box(p, vec2(x - 0.3 * min(cell, 0.12), y), vec2(x + 0.3 * min(cell, 0.12), y + hgt)));
                if (k > 0) {                                 // lines up to the two numbers that were added
                    float xa = (float(2 * i) + 0.5) * W / float(2 * n), xb = (float(2 * i + 1) + 0.5) * W / float(2 * n);
                    float d = min(segment(p, vec2(x, y + hgt), vec2(xa, y + 0.19)), segment(p, vec2(x, y + hgt), vec2(xb, y + 0.19)));
                    col = mix(col, vec3(0.6), 1.0 - smoothstep(0.001, 0.003, d));
                }
            }
        }
        for (int i = 0; i < 8; i++) sums[i] = sums[2 * i] + sums[2 * i + 1];   // the next row
    }
    fragColor = vec4(col, 1.0);
}
