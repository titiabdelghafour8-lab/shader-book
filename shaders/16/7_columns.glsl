#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D rows;         // the first pass, 7_rows
out vec4 fragColor;

// Fourier, second pass: the same sum down each column. The result is the 2D transform F(u, v).
const int N = 128;
vec2 mul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }   // complex product
void main(void) {
    ivec2 uv = ivec2(gl_FragCoord.xy);
    if (uv.x >= N || uv.y >= N) { fragColor = vec4(0.0); return; }
    vec2 sum = vec2(0.0);
    for (int y = 0; y < N; y++) {
        float a = -6.2831853 * float(uv.y * y % N) / float(N);
        sum += mul(texelFetch(rows, ivec2(uv.x, y), 0).rg, vec2(cos(a), sin(a)));
    }
    fragColor = vec4(sum, 0.0, 1.0);
}
