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

// A hypercube in your hand. Drag across the picture: left-right turns it in the XW plane, up-down in the YW
// plane; without the mouse it turns by itself. Its 32 edges are tubes in the 3D shadow, colored by w; the
// inner cube is the far one in w, the outer cube the near one, and as it turns, they trade places through
// the six others, which look like frustums but are cubes too.
float capsule(vec3 p, vec3 a, vec3 b, float r) { vec3 pa = p - a, ba = b - a; return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)) - r; }
vec3 P3[16]; float W4[16];
float scene(vec3 p, out float w) {
    float d = 1e9; w = 0.0;
    for (int i = 0; i < 16; i++)
        for (int k = 0; k < 4; k++) {
            int j = i ^ (1 << k);
            if (j < i) continue;
            vec3 a = P3[i], b = P3[j], ba = b - a;
            float h = clamp(dot(p - a, ba) / dot(ba, ba), 0.0, 1.0);
            float e = length(p - a - ba * h) - 0.045;
            if (e < d) { d = e; w = mix(W4[i], W4[j], h); }
        }
    for (int i = 0; i < 16; i++) { float e = length(p - P3[i]) - 0.08; if (e < d) { d = e; w = W4[i]; } }
    return d;
}
void main(void) {
    vec2 m = mouse.x > 0.0 ? mouse.xy / resolution : vec2(0.5 + 0.08 * time, 0.4 + 0.05 * time);
    float axw = 6.2831853 * m.x, ayw = 6.2831853 * (m.y - 0.5);
    for (int i = 0; i < 16; i++) {
        vec4 c = rotYW(rotXW(corner(i), axw), ayw);
        P3[i] = project(c, 3.0) * 0.6; W4[i] = c.w;
    }
    vec2 uv = (gl_FragCoord.xy - 0.5 * resolution) / resolution.y;
    vec3 ro = vec3(3.0 * sin(0.6), 1.4, 3.0 * cos(0.6)), fw = normalize(-ro), rt = normalize(cross(fw, vec3(0, 1, 0)));
    vec3 rd = normalize(fw + uv.x * rt + uv.y * cross(rt, fw));
    vec3 col = mix(vec3(0.03, 0.03, 0.06), vec3(0.08, 0.07, 0.12), uv.y + 0.5);
    float t = 0.0, w;
    for (int i = 0; i < 80; i++) {
        float d = scene(ro + t * rd, w);
        if (d < 1e-3) {
            vec3 p = ro + t * rd; vec2 e = vec2(1e-3, 0.0); float ww;
            vec3 n = normalize(vec3(scene(p + e.xyy, ww) - scene(p - e.xyy, ww), scene(p + e.yxy, ww) - scene(p - e.yxy, ww), scene(p + e.yyx, ww) - scene(p - e.yyx, ww)));
            col = wColor(w) * (0.25 + 0.75 * max(dot(n, normalize(vec3(0.4, 0.9, 0.5))), 0.0)) + 0.2 * pow(max(dot(reflect(rd, n), normalize(vec3(0.4, 0.9, 0.5))), 0.0), 16.0);
            break;
        }
        t += d;
        if (t > 8.0) break;
    }
    fragColor = vec4(col, 1.0);
}
