#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// The ocean's spectrum (Tessendorf, after Phillips): a 100 m square of sea, 64 x 64 waves.
const int N = 64;
const float L = 100.0, G = 9.81, PI = 3.14159265;
const float WIND = 6.0;                        // m/s: solution 1, a light breeze
const vec2 WIND_DIR = vec2(1.0, 0.3) / 1.0440307;
const float A = 3e-6, CHOP = 1.2;              // the spectrum's size, and how pointed the crests are

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 gauss(vec2 n) {                           // two independent normal numbers (Box and Muller), fixed for each wave
    float u = max(hash(n + 0.17), 1e-6), v = hash(n + 5.31);
    return sqrt(-2.0 * log(u)) * vec2(cos(2.0 * PI * v), sin(2.0 * PI * v));
}
vec2 h0(vec2 n) {                              // the wave's starting amplitude and phase, as a complex number
    if (n.x == float(-N / 2) || n.y == float(-N / 2)) return vec2(0.0);   // keeps the sum exactly real
    vec2 k = 2.0 * PI * n / L;
    float kl = length(k);
    if (kl < 1e-6) return vec2(0.0);
    float Lw = WIND * WIND / G;                // the largest waves this wind can raise
    float c = dot(k / kl, WIND_DIR);
    float phillips = A * exp(-1.0 / (kl * Lw * kl * Lw)) / (kl * kl * kl * kl) * c * c * exp(-kl * kl * 0.04);
    return gauss(n) * sqrt(phillips * 0.5);
}
vec2 cmul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }
vec2 conj(vec2 a) { return vec2(a.x, -a.y); }
vec2 cexp(float a) { return vec2(cos(a), sin(a)); }
// The wave n at time t: h0(k) e^(i w t) + conj(h0(-k)) e^(-i w t), with w^2 = g |k| (deep water).
vec2 heightWave(vec2 n, float t) {
    float w = sqrt(G * length(2.0 * PI * n / L));
    return cmul(h0(n), cexp(w * t)) + cmul(conj(h0(-n)), cexp(-w * t));
}

// Solution 1: a calm sea. The same first pass, with less wind.
// The ocean, first pass: for each x (column of this pass) and each wave row nz (row), add up the waves
// along x. Red and green: the height, plus i times the sideways shift dx. Blue and alpha: the shift dz.
// Only the 64 x 64 pixels in the corner are used. Render target: RGBA 32F.
void main(void) {
    ivec2 c = ivec2(gl_FragCoord.xy);
    if (c.x >= N || c.y >= N) { fragColor = vec4(0.0); return; }
    float nz = float(c.y - N / 2);
    vec2 a = vec2(0.0), b = vec2(0.0);
    for (int i = 0; i < N; i++) {
        vec2 n = vec2(float(i - N / 2), nz);
        vec2 H = heightWave(n, time);
        vec2 kh = length(n) > 0.0 ? normalize(n) : vec2(0.0);
        vec2 Dx = CHOP * cmul(vec2(0.0, kh.x), H);            // i (kx / |k|) H: shifts water toward the crests
        vec2 Dz = CHOP * cmul(vec2(0.0, kh.y), H);            // (with these phases; see the chapter)
        vec2 e = cexp(2.0 * PI * float((i - N / 2) * c.x) / float(N));
        a += cmul(H + cmul(vec2(0.0, 1.0), Dx), e);          // H + i Dx: two real results in one sum
        b += cmul(Dz, e);
    }
    fragColor = vec4(a, b);
}
