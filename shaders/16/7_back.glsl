#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D freqs;     // the second pass, 7_columns
out vec4 fragColor;

// Fourier, third pass: keep the frequencies inside a circle whose radius grows with time, and undo the
// column sums: the sum over v of F(u, v) e^(+2 pi i v y / N), divided by N.
const int N = 128;
vec2 mul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }
float keep(int u, int v) {
    float fu = float(u < N / 2 ? u : u - N), fv = float(v < N / 2 ? v : v - N);   // frequencies -64 .. 63
    float radius = pow(2.0, 1.0 + 6.0 * fract(time / 12.0));                     // 2 to 128, every 12 s
    return length(vec2(fu, fv)) <= radius ? 1.0 : 0.0;
}
void main(void) {
    ivec2 uy = ivec2(gl_FragCoord.xy);
    if (uy.x >= N || uy.y >= N) { fragColor = vec4(0.0); return; }
    vec2 sum = vec2(0.0);
    for (int v = 0; v < N; v++) {
        float a = 6.2831853 * float(v * uy.y % N) / float(N);
        sum += keep(uy.x, v) * mul(texelFetch(freqs, ivec2(uy.x, v), 0).rg, vec2(cos(a), sin(a)));
    }
    fragColor = vec4(sum / float(N), 0.0, 1.0);
}
