#version 150
uniform float time;
uniform vec2 resolution;
uniform vec4 mouse;              // KodeLife: Mouse Simple, vec4, Drag + Start, in pixels
out vec4 fragColor;

// ---- The debugging kit: copy this block into any shader. ----

// A value as a color. lo..hi goes from dark blue through green to yellow. Below lo: blue stripes. Above hi:
// red stripes. NaN: magenta. Infinity: white and green stripes. Every bad case has its own look, so a
// wrong value can't hide among the right ones.
vec3 show(float x, float lo, float hi) {
    float stripe = step(0.5, fract((gl_FragCoord.x + gl_FragCoord.y) / 8.0));
    if (isnan(x)) return vec3(1.0, 0.0, 1.0);
    if (isinf(x)) return mix(vec3(1.0), vec3(0.0, 0.8, 0.0), stripe);
    float t = (x - lo) / (hi - lo);
    if (t < 0.0) return mix(vec3(0.0, 0.1, 0.5), vec3(0.2, 0.4, 1.0), stripe);
    if (t > 1.0) return mix(vec3(0.5, 0.0, 0.0), vec3(1.0, 0.3, 0.2), stripe);
    return clamp(vec3(-0.1 + 1.6 * t * t, 0.1 + 0.85 * sin(2.6 * t), 0.45 + 0.5 * sin(4.0 * t + 0.3) - 0.3 * t), 0.0, 1.0);
}

// A signed value: blue below 0, white at 0, red above; full color at plus or minus r. Thin lines every r/4.
vec3 showSigned(float x, float r) {
    if (isnan(x) || isinf(x)) return show(x, 0.0, 1.0);
    float t = clamp(x / r, -1.0, 1.0);
    vec3 c = t < 0.0 ? mix(vec3(1.0), vec3(0.15, 0.35, 0.9), -t) : mix(vec3(1.0), vec3(0.9, 0.25, 0.15), t);
    float q = abs(fract(x / r * 4.0 + 0.5) - 0.5) / fwidth(x / r * 4.0);
    return c * mix(0.75, 1.0, clamp(q, 0.0, 1.0));
}

// Digits 3 cells wide and 5 high, one bit per cell, top row first: 0 to 9, then '-', '.', 'e'.
int glyphBits(int g) {
    int b[13] = int[13](31599, 11415, 29671, 29647, 23497, 31183, 31215, 29257, 31727, 31695, 448, 2, 31207);
    return b[g];
}
// 1 inside glyph g, for p in cells (x 0..3 to the right, y 0..5 upward).
float glyph(vec2 p, int g) {
    if (p.x < 0.0 || p.x >= 3.0 || p.y < 0.0 || p.y >= 5.0) return 0.0;
    int bit = 14 - ((4 - int(p.y)) * 3 + int(p.x));
    return float((glyphBits(g) >> bit) & 1);
}

// 1 on the pixels of v written with 'decimals' decimals, from the corner 'at' (bottom left), each cell
// s pixels. Up to 7 digits before the point (fewer with 3 decimals); larger numbers, NaN and infinity come
// out as 'eee', so you see that they are.
float printNumber(vec2 frag, vec2 at, float s, float v, int decimals) {
    vec2 p = (frag - at) / s;
    if (p.y < 0.0 || p.y >= 5.0 || p.x < 0.0) return 0.0;
    int k = int(p.x / 4.0);                                  // which character: 4 cells each, 1 of space
    vec2 q = vec2(p.x - 4.0 * float(k), p.y);
    int scale = decimals == 0 ? 1 : decimals == 1 ? 10 : decimals == 2 ? 100 : 1000;
    if (isnan(v) || isinf(v) || abs(v) >= 9999999.5 || abs(v) * float(scale) >= 4.0e9) return k < 3 ? glyph(q, 12) : 0.0;
    uint w = uint(abs(v) * float(scale) + 0.5);              // the number, rounded, without its point
    uint whole = w / uint(scale);
    int nd = 1;                                              // digits before the point
    for (uint t = whole; t >= 10u; t /= 10u) nd++;
    if (v < 0.0 && w > 0u) { if (k == 0) return glyph(q, 10); k--; }
    if (k < nd) {
        uint d = whole;
        for (int i = 0; i < nd - 1 - k; i++) d /= 10u;
        return glyph(q, int(d % 10u));
    }
    if (decimals == 0) return 0.0;
    if (k == nd) return glyph(q, 11);
    int j = k - nd - 1;                                      // which decimal
    if (j >= decimals) return 0.0;
    uint d = w;
    for (int i = 0; i < decimals - 1 - j; i++) d /= 10u;
    return glyph(q, int(d % 10u));
}

// Write v at 'at', white on a dark box, onto col.
vec3 label(vec3 col, vec2 frag, vec2 at, float s, float v, int decimals) {
    vec2 p = (frag - at) / s;
    if (p.x > -1.0 && p.x < 4.0 * 10.0 && p.y > -1.0 && p.y < 6.0) col = mix(col, vec3(0.0), 0.6);
    return mix(col, vec3(1.0), printNumber(frag, at, s, v, decimals));
}

// The probe: where the mouse is, or the middle of the picture before anyone clicks.
vec2 probe() { return mouse.x > 0.0 ? mouse.xy : 0.5 * resolution; }

// ---- end of the kit ----

// ---- Four dimensions: points are vec4 (x, y, z, w). A rotation turns one plane, the other two axes stay. ----
vec4 rotXW(vec4 p, float a) { float c = cos(a), s = sin(a); return vec4(c * p.x - s * p.w, p.y, p.z, s * p.x + c * p.w); }
vec4 rotYW(vec4 p, float a) { float c = cos(a), s = sin(a); return vec4(p.x, c * p.y - s * p.w, p.z, s * p.y + c * p.w); }
vec4 rotZW(vec4 p, float a) { float c = cos(a), s = sin(a); return vec4(p.x, p.y, c * p.z - s * p.w, s * p.z + c * p.w); }
vec4 rotXY(vec4 p, float a) { float c = cos(a), s = sin(a); return vec4(c * p.x - s * p.y, s * p.x + c * p.y, p.z, p.w); }
vec4 rotXZ(vec4 p, float a) { float c = cos(a), s = sin(a); return vec4(c * p.x - s * p.z, p.y, s * p.x + c * p.z, p.w); }
vec4 rotYZ(vec4 p, float a) { float c = cos(a), s = sin(a); return vec4(p.x, c * p.y - s * p.z, s * p.y + c * p.z, p.w); }

// A 4D point's shadow in 3D, seen by an eye on the w axis at distance d: nearer in w looks bigger.
vec3 project(vec4 p, float d) { return p.xyz * d / (d - p.w); }

// The tesseract's corners are the 16 points (+-1, +-1, +-1, +-1): corner number i has bit k set when
// coordinate k is +1. Two corners share an edge when their numbers differ in exactly one bit.
vec4 corner(int i) { return vec4(float(i & 1), float((i >> 1) & 1), float((i >> 2) & 1), float((i >> 3) & 1)) * 2.0 - 1.0; }

// Colors along the hidden axis w: blue far (w = -1), orange near (w = +1).
vec3 wColor(float w) { return mix(vec3(0.25, 0.5, 1.0), vec3(1.0, 0.55, 0.2), clamp(0.5 + 0.5 * w, 0.0, 1.0)); }

// The tesseract's shadow: its 16 corners, rotated in 4D, then projected to 3D (an eye on the w axis), then
// to the screen. Its 32 edges are drawn as lines, colored by w. The rotation turns two planes at once, XW
// and YZ, at different speeds: a double rotation, which leaves only the center in place.
float segDist(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)); }
vec2 toScreen(vec3 q) { q = vec3(q.x, q.y * 0.9 + q.z * 0.3, q.z * 0.9 - q.y * 0.3); return q.xy * 3.0 / (6.0 - q.z); }

void main(void) {
    vec2 p = (gl_FragCoord.xy - 0.5 * resolution) / resolution.y * 3.2;
    float px = 3.2 / resolution.y;
    vec3 col = vec3(0.04, 0.04, 0.07);
    float a = 0.5 * time, b = 0.31 * time;
    vec2 s[16]; float w[16];
    for (int i = 0; i < 16; i++) {
        vec4 c = rotYZ(rotXW(corner(i), a), b);
        s[i] = toScreen(project(c, 3.0));
        w[i] = c.w;
    }
    for (int i = 0; i < 16; i++)
        for (int k = 0; k < 4; k++) {
            int j = i ^ (1 << k);
            if (j < i) continue;                             // each edge once
            float d = segDist(p, s[i], s[j]);
            float t = clamp(dot(p - s[i], s[j] - s[i]) / dot(s[j] - s[i], s[j] - s[i]), 0.0, 1.0);
            if (d < 1.5 * px) col = mix(col, wColor(mix(w[i], w[j], t)), smoothstep(1.5 * px, 0.5 * px, d));
        }
    for (int i = 0; i < 16; i++) if (length(p - s[i]) < 4.0 * px) col = wColor(w[i]);
    fragColor = vec4(col, 1.0);
}
