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

// Hard: the rotation that slides every point along its own circle. Multiplying both complex coordinates by
// e^(i a) turns 4D in two planes at once by the same angle (an isoclinic rotation), and leaves z1 conj(z2),
// hence the point of the sphere below, unchanged: each circle moves into itself. Beads on the circles show it.
// The Hopf fibration (Heinz Hopf, 1931). The 3-sphere, the points of 4D space at distance 1 from the center,
// is made of circles, one for each point of an ordinary sphere. Here: 3 rings of 12 points on the ordinary
// sphere, at three latitudes, each point giving its circle, projected into 3D (stereographically, from the
// point (0, 0, 0, 1)). Each latitude's circles fill a torus, nested inside one another; any two circles are
// linked once. The colors follow the points' longitudes. A slow 4D rotation turns the whole picture.
// The circle over the point with polar angle theta and longitude phi: in complex coordinates of 4D,
// z1 = cos(theta/2) e^(i t), z2 = sin(theta/2) e^(i (t - phi)), for t from 0 to 2 pi.
vec4 fiberPoint(float theta, float phi, float t) {
    return vec4(cos(0.5 * theta) * vec2(cos(t), sin(t)), sin(0.5 * theta) * vec2(cos(t - phi), sin(t - phi)));
}
vec3 stereo(vec4 p) { return p.xyz / (1.0 - p.w); }

// A circle in 3D through three points: its center, its unit normal, its radius.
void circle3(vec3 a, vec3 b, vec3 c, out vec3 C, out vec3 N, out float R) {
    vec3 ab = b - a, ac = c - a, n = cross(ab, ac);
    C = a + (dot(ac, ac) * cross(n, ab) + dot(ab, ab) * cross(ac, n)) / (2.0 * dot(n, n));
    N = normalize(n); R = length(a - C);
}
float torusDist(vec3 p, vec3 C, vec3 N, float R, float r) {
    vec3 q = p - C; float h = dot(q, N);
    return length(vec2(length(q - h * N) - R, h)) - r;
}

vec3 FC[36], FN[36]; float FR[36]; vec3 FCOL[36];
vec3 BEAD[36];
float scene(vec3 p, out int id) {
    float d = 1e9; id = 0;
    for (int i = 0; i < 36; i++) {
        float e = torusDist(p, FC[i], FN[i], FR[i], 0.02);
        if (e < d) { d = e; id = i; }
        e = length(p - BEAD[i]) - 0.09;
        if (e < d) { d = e; id = 36 + i; }
    }
    return d;
}

void main(void) {
    float spin = 0.2 * time;
    for (int i = 0; i < 36; i++) {
        float theta = 3.14159265 * (0.22 + 0.16 * float(i / 12)), phi = 6.2831853 * float(i % 12) / 12.0;
        vec3 q[3];
        for (int k = 0; k < 3; k++) q[k] = stereo(rotZW(rotXY(fiberPoint(theta, phi, 2.0943951 * float(k)), 0.0), 0.35 * sin(spin)));
        circle3(q[0], q[1], q[2], FC[i], FN[i], FR[i]);
        FCOL[i] = 0.55 + 0.45 * cos(phi + vec3(0.0, 2.1, 4.2));
        FCOL[i] *= 0.6 + 0.2 * float(i / 12);
        BEAD[i] = stereo(rotZW(fiberPoint(theta, phi, 0.6 * time + float(i)), 0.35 * sin(spin)));   // e^(i a) on both: t grows
    }
    vec2 uv = (gl_FragCoord.xy - 0.5 * resolution) / resolution.y;
    float a = 0.15 * time;
    vec3 ro = 4.2 * vec3(sin(a), 0.45, cos(a)), fw = normalize(-ro), rt = normalize(cross(fw, vec3(0, 1, 0)));
    vec3 rd = normalize(fw + uv.x * rt + uv.y * cross(rt, fw));
    vec3 col = mix(vec3(0.03, 0.03, 0.06), vec3(0.09, 0.08, 0.13), uv.y + 0.5);
    float t = 0.0; int id;
    for (int i = 0; i < 120; i++) {
        float d = scene(ro + t * rd, id);
        if (d < 1e-3) {
            vec3 p = ro + t * rd; vec2 e = vec2(1e-3, 0.0); int k;
            vec3 n = normalize(vec3(scene(p + e.xyy, k) - scene(p - e.xyy, k), scene(p + e.yxy, k) - scene(p - e.yxy, k), scene(p + e.yyx, k) - scene(p - e.yyx, k)));
            vec3 l = normalize(vec3(0.5, 0.8, 0.3));
            vec3 base = id < 36 ? FCOL[id] * 0.7 : vec3(1.0);
            col = base * (0.25 + 0.75 * max(dot(n, l), 0.0)) + 0.25 * pow(max(dot(reflect(rd, n), l), 0.0), 24.0);
            break;
        }
        t += d;
        if (t > 20.0) break;
    }
    fragColor = vec4(col, 1.0);
}
