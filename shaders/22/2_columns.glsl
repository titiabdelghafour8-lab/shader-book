#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D rows;          // the first pass, 2_rows
out vec4 fragColor;

// The ocean, second pass: add up the first pass down each column. Red: height h. Green: shift dx.
// Blue: shift dz. In meters, at the point (x, z) = (column, row) * 100 m / 64.
const int N = 64;
const float PI = 3.14159265;
vec2 cmul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }
void main(void) {
    ivec2 c = ivec2(gl_FragCoord.xy);
    if (c.x >= N || c.y >= N) { fragColor = vec4(0.0); return; }
    vec2 a = vec2(0.0), b = vec2(0.0);
    for (int j = 0; j < N; j++) {
        vec4 r = texelFetch(rows, ivec2(c.x, j), 0);
        vec2 e = vec2(cos(2.0 * PI * float((j - N / 2) * c.y) / float(N)), sin(2.0 * PI * float((j - N / 2) * c.y) / float(N)));
        a += cmul(r.xy, e);
        b += cmul(r.zw, e);
    }
    fragColor = vec4(a.x, a.y, b.x, b.y);   // h, dx, dz, and what should be 0
}
