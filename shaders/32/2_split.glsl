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
uniform sampler2D state;         // KodeLife: a Previous Render Pass parameter pointed at the pass 2_split_state

// Four panels of 32 by 18 cells. Top left: the field. Top right: the potential p found so far (orange
// high, blue low). Bottom left: grad p, the pushing part. Bottom right: what's left, field - grad p, the
// swirling part; the white tick under it is how much divergence it still has, compared with the field's.
float p(ivec2 c) { return texelFetch(state, clamp(c, ivec2(0), ivec2(NX, NY) - 1), 0).r; }
vec2 gradP(ivec2 c) { return 0.5 * vec2(p(c + ivec2(1, 0)) - p(c - ivec2(1, 0)), p(c + ivec2(0, 1)) - p(c - ivec2(0, 1))); }
float arrow(vec2 q, vec2 v) {                    // q: position in the cell (-0.5..0.5); an arrow for v
    float len = length(v);
    if (len < 1e-4) return 1e9;
    vec2 d = v / len * min(len * 0.45, 0.45), a = -0.5 * d, b = 0.5 * d;
    vec2 pa = q - a, ba = b - a;
    float s = length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
    vec2 u = normalize(d), n = vec2(-u.y, u.x);
    vec2 h = q - b;                               // the head: a small triangle at b
    float head = max(dot(h, u) + 0.0, abs(dot(h, n)) - 0.5 * max(-dot(h, u), 0.0)) ;
    return min(s, max(head, -dot(h, u) - 0.18));
}
void main(void) {
    vec2 half_ = 0.5 * resolution;
    ivec2 panel = ivec2(gl_FragCoord.xy / half_);
    vec2 inPanel = (gl_FragCoord.xy - vec2(panel) * half_) / half_;          // 0..1
    vec2 x = inPanel * vec2(NX, NY);                                       // in cells
    ivec2 c = ivec2(floor(x));
    vec2 q = x - vec2(c) - 0.5;
    float px = float(NX) / half_.x;                                        // a pixel, in cells
    vec3 col = vec3(0.06, 0.065, 0.075);
    vec2 v = vec2(0.0);
    vec3 ink = vec3(0.9);
    if (panel == ivec2(0, 1)) v = field(c);
    if (panel == ivec2(1, 1)) {
        float val = p(c) / 3.0;
        col = mix(vec3(0.06, 0.065, 0.075), val > 0.0 ? vec3(1.0, 0.55, 0.2) : vec3(0.25, 0.5, 1.0), clamp(abs(val), 0.0, 1.0));
    }
    if (panel == ivec2(0, 0)) { v = gradP(c); ink = vec3(1.0, 0.65, 0.3); }
    if (panel == ivec2(1, 0)) { v = field(c) - gradP(c); ink = vec3(0.45, 0.8, 1.0); }
    if (panel != ivec2(1, 1)) col = mix(col, ink, clamp(0.5 - (arrow(q, v * 2.0) - 0.04) / px, 0.0, 1.0));
    // the divergence left in the swirling part, over the field's: averaged over the cells
    if (panel == ivec2(1, 0) && inPanel.y < 0.04) {
        float a = 0.0, b = 0.0;
        for (int j = 1; j < NY - 1; j++) for (int i = 1; i < NX - 1; i++) {
            ivec2 k = ivec2(i, j);
            float d = divergence(k) - 0.5 * (gradP(k + ivec2(1, 0)).x - gradP(k - ivec2(1, 0)).x + gradP(k + ivec2(0, 1)).y - gradP(k - ivec2(0, 1)).y);
            a += abs(d); b += abs(divergence(k));
        }
        col = inPanel.x < a / b ? vec3(1.0) : vec3(0.2);
    }
    if (abs(gl_FragCoord.x - half_.x) < 1.0 || abs(gl_FragCoord.y - half_.y) < 1.0) col = vec3(0.4);
    fragColor = vec4(col, 1.0);
}
