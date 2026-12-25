#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// ---- A field to split: 32 by 18 cells ----
// w = grad(phi) + perp(psi), where perp(psi) = (d psi / dy, -d psi / dx) is the swirling part (no
// divergence) and grad(phi) the pushing part (no curl). Walls all around: the swirling part runs along
// them (psi is 0 there), the pushing part's normal derivative is 0 there. Cell (i, j) has its center at
// (i + 0.5, j + 0.5); the box is 32 by 18 cells.
const int NX = 32, NY = 18;
const float PI = 3.14159265;
vec2 gradPhi(vec2 x) {                           // phi = 3 cos(2 pi x / 32) cos(pi y / 18)
    float a = 2.0 * PI / float(NX), b = PI / float(NY);
    return 3.0 * vec2(-a * sin(a * x.x) * cos(b * x.y), -b * cos(a * x.x) * sin(b * x.y));
}
vec2 perpPsi(vec2 x) {                           // psi = 4 sin(pi x / 32) sin(pi y / 18) + 2 sin(3 pi x / 32) sin(2 pi y / 18)
    float a = PI / float(NX), b = PI / float(NY);
    vec2 g = 4.0 * vec2(a * cos(a * x.x) * sin(b * x.y), b * sin(a * x.x) * cos(b * x.y))
           + 2.0 * vec2(3.0 * a * cos(3.0 * a * x.x) * sin(2.0 * b * x.y), 2.0 * b * sin(3.0 * a * x.x) * cos(2.0 * b * x.y));
    return vec2(g.y, -g.x);
}
vec2 field(ivec2 c) { vec2 x = vec2(c) + 0.5; return gradPhi(x) + perpPsi(x); }
// the divergence at a cell: centered differences of the field
float divergence(ivec2 c) {
    return 0.5 * (field(c + ivec2(1, 0)).x - field(c - ivec2(1, 0)).x + field(c + ivec2(0, 1)).y - field(c - ivec2(0, 1)).y);
}
uniform sampler2D state;         // KodeLife: a Previous Render Pass parameter pointed at this same pass

// Find the pushing part's potential p, from its divergence: the laplacian of p must equal the field's
// divergence. Jacobi's method: each frame, every cell replaces p by the average of its 4 neighbors,
// minus a quarter of the divergence. At a wall, the missing neighbor counts as the cell itself (so p's
// slope across the wall is 0). Cell (i, j) keeps p in red; pixel (32, 0) counts the rounds.
float p(ivec2 c) { return texelFetch(state, clamp(c, ivec2(0), ivec2(NX, NY) - 1), 0).r; }
void main(void) {
    ivec2 c = ivec2(gl_FragCoord.xy);
    if (time < 0.1) { fragColor = vec4(0.0); return; }
    if (c == ivec2(NX, 0)) { fragColor = texelFetch(state, c, 0) + vec4(1.0, 0.0, 0.0, 0.0); return; }
    if (c.x >= NX || c.y >= NY) { fragColor = vec4(0.0); return; }
    float sum = p(c + ivec2(1, 0)) + p(c - ivec2(1, 0)) + p(c + ivec2(0, 1)) + p(c - ivec2(0, 1));
    fragColor = vec4(0.25 * (sum - divergence(c)), 0.0, 0.0, 1.0);
}
