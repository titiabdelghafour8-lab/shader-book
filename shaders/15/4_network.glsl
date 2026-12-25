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

// Batcher's bitonic network for 16 numbers: 16 wires from left to right, 10 rounds of compare-and-swap.
// Each wire is colored by the number it carries; vertical marks are the comparisons, the arrow toward the larger
void main(void) {
    vec2 p = gl_FragCoord.xy / resolution.xy;
    int wire = int(floor(16.0 * (1.0 - p.y)));               // wire 0 at the top
    float fy = fract(16.0 * (1.0 - p.y));
    float x = p.x * 11.0;                                    // 11 columns: before round 0, ... after round 9
    int col0 = int(floor(x));
    float k[16];
    for (int i = 0; i < 16; i++) k[i] = hash(float(i) + 3.0 * floor(time / 6.0));
    int round = 0;
    vec3 col = vec3(0.05, 0.06, 0.1);
    for (int size = 2; size <= 16; size <<= 1)
        for (int gap = size >> 1; gap > 0; gap >>= 1) {
            if (round == col0) {                             // this column shows round 'round': draw its comparisons
                for (int t = 0; t < 8; t++) {
                    int a = 2 * t - (t & (gap - 1)), b = a + gap;
                    bool up = (a & size) == 0;
                    float cx = float(round) + 0.15 + 0.7 * (float(t) + 0.5) / 8.0;   // side by side, so none overlap
                    float wy = 16.0 * (1.0 - p.y) - 0.5;                              // in wires
                    vec2 q = vec2((x - cx) * resolution.x / 11.0, (wy) * resolution.y / 16.0);   // in pixels
                    float ya = float(a) * resolution.y / 16.0, yb = float(b) * resolution.y / 16.0;
                    if (abs(q.x) < 1.0 && q.y > ya && q.y < yb) col = vec3(0.85);
                    float yb2 = up ? yb : ya;                // the larger number goes to this end
                    if (length(q - vec2(0.0, yb2)) < 4.0) col = vec3(1.0);
                    if (length(q - vec2(0.0, up ? ya : yb)) < 2.5) col = vec3(0.85);
                }
            }
            if (round < col0) {                              // the rounds already passed: do them
                for (int t = 0; t < 8; t++) {
                    int a = 2 * t - (t & (gap - 1)), b = a + gap;
                    bool up = (a & size) == 0;
                    if ((k[a] > k[b]) == up) { float s = k[a]; k[a] = k[b]; k[b] = s; }
                }
            }
            round++;
        }
    if (abs(fy - 0.5) < 0.12 && col.g < 0.8)                 // the wire, in the color of its number
        col = 0.5 + 0.5 * cos(6.2832 * (0.8 * k[wire] + vec3(0.0, 0.33, 0.67)));
    fragColor = vec4(col, 1.0);
}
