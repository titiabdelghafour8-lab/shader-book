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

// ---- Tilings {p, q}: regular p-gons, q at each corner, on the sphere (k = 1), the flat plane (k = 0) or
// the hyperbolic plane (k = -1). The sphere is drawn by stereographic projection, the hyperbolic plane in
// Poincare's disc; in both, mirrors are lines through the center or circles. ----

// The triangle that tiles everything: its corner O at the center, with angle pi/p; M, the middle of a
// polygon's edge, at (m, 0), with a right angle; V, a polygon's corner, with angle pi/q. Its third side,
// the polygon's edge, is a mirror: the line x = m (flat), or a circle centered at (c, 0), radius r.
struct Tiling { float p, q; int k; float m, c, r; };

Tiling makeTiling(float p, float q, int k) {
    Tiling T; T.p = p; T.q = q; T.k = k;
    float a = 3.14159265 / p, b = 3.14159265 / q;
    if (k < 0) {
        float OM = acosh(cos(b) / sin(a));          // hyperbolic right triangle: cos B = cosh(OM) sin A
        T.m = tanh(0.5 * OM);                       // in the disc, distance s from the center sits at tanh(s/2)
        T.c = (1.0 + T.m * T.m) / (2.0 * T.m);      // the circle through M, meeting the unit circle at right angles
        T.r = T.c - T.m;
    } else if (k > 0) {
        float OM = acos(cos(b) / sin(a));           // spherical: cos B = cos(OM) sin A
        T.m = tan(0.5 * OM);                        // stereographic: angle s from the center sits at tan(s/2)
        T.c = (T.m * T.m - 1.0) / (2.0 * T.m);      // a great circle through M: c^2 = r^2 - 1
        T.r = T.m - T.c;
    } else {
        T.m = 0.5; T.c = 0.0; T.r = 0.0;            // flat: the edge is the line x = 0.5
    }
    return T;
}

// Reflect z into the triangle; n counts the reflections (its parity tells the triangle's two kinds apart).
vec2 fold(vec2 z, Tiling T, out int n) {
    n = 0;
    float sector = 3.14159265 / T.p;
    for (int i = 0; i < 60; i++) {
        // into the wedge between angles 0 and pi/p, through the mirrors at multiples of pi/p
        float a = atan(z.y, z.x);
        if (a < 0.0) a += 6.2831853;
        int s = int(floor(a / sector));
        n += s;
        float b = a - float(s) * sector;
        if (s % 2 == 1) b = sector - b;
        z = length(z) * vec2(cos(b), sin(b));
        // across the edge mirror, if we are on its far side
        bool far;
        if (T.k == 0) { far = z.x > T.m; if (far) z.x = 2.0 * T.m - z.x; }
        else {
            vec2 d = z - vec2(T.c, 0.0);
            float d2 = dot(d, d);
            far = T.k < 0 ? d2 < T.r * T.r : d2 > T.r * T.r;
            if (far) z = vec2(T.c, 0.0) + T.r * T.r * d / d2;     // inversion in the circle
        }
        if (!far) break;
        n++;
    }
    return z;
}

// How far the folded z is from the polygon's edge, in the model's own units (0 on the edge).
float edgeDistance(vec2 z, Tiling T) {
    return T.k == 0 ? abs(z.x - T.m) : abs(length(z - vec2(T.c, 0.0)) - T.r);
}

// The model's scale: a small step dz at z is a step of lambda(z) |dz| on the sphere or the hyperbolic plane.
// Mirrors keep true lengths, so a pixel at z, folded to f, covers lambda(z) / lambda(f) times as much model.
float lambda(vec2 z, Tiling T) {
    return T.k == 0 ? 1.0 : 2.0 / (1.0 + float(T.k) * dot(z, z));
}
// The width of one pixel at the folded point, in the model's units, from the unfolded z (which is smooth).
float pixelAt(vec2 z, vec2 f, Tiling T) {
    return length(fwidth(z)) * lambda(z, T) / lambda(f, T);
}

// Where parallels split. White: a line L, the horizontal diameter. P: a point above it. Through P, a line
// turns slowly: red while it meets L, green while it doesn't. Yellow: the two lines through P that meet L
// only at the edge of the disc, infinitely far away; every line through P between them misses L.
// Behind, faintly, the tiling {7,3}.

// The line through P in direction t: a circle orthogonal to the unit circle (center C, radius r), or a
// diameter when P lies on it (then r < 0 and C holds the direction).
void lineThrough(vec2 P, vec2 t, out vec2 C, out float r) {
    vec2 n = vec2(-t.y, t.x);
    float pn = dot(P, n);
    if (abs(pn) < 1e-5) { C = t; r = -1.0; return; }
    float s = (1.0 - dot(P, P)) / (2.0 * pn);            // |P + s n|^2 = 1 + s^2: the circle meets the edge at right angles
    C = P + s * n; r = abs(s);
}
// The line through P and the point B of the edge.
void lineToEdge(vec2 P, vec2 B, out vec2 C, out float r) {
    // the center lies on the tangent to the edge at B (so the circle is orthogonal) and is as far from P as from B
    vec2 tB = vec2(-B.y, B.x);
    float s = -dot(B - P, B - P) / (2.0 * dot(tB, B - P));   // |B + s tB - P|^2 = s^2
    C = B + s * tB; r = abs(s);
}
float distToLine(vec2 z, vec2 C, float r) {
    return r < 0.0 ? abs(dot(z, vec2(-C.y, C.x))) : abs(length(z - C) - r);
}
bool meetsL(vec2 C, float r) {                            // its two ends on the edge lie on opposite sides of y = 0
    if (r < 0.0) return abs(C.y) > 1e-5;                  // a diameter other than L itself
    vec2 F = C / dot(C, C);                               // the chord between the ends: X . C = 1
    float h = sqrt(max(1.0 - 1.0 / dot(C, C), 0.0));
    vec2 perp = normalize(vec2(-C.y, C.x));
    return (F.y + h * perp.y) * (F.y - h * perp.y) < 0.0;
}

void main(void) {
    vec2 uv = (gl_FragCoord.xy - 0.5 * resolution) / (0.47 * resolution.y);
    float px = 2.0 / (0.47 * resolution.y);
    vec3 col = vec3(0.06, 0.06, 0.09);
    vec2 P = vec2(0.0, 0.45);
    if (dot(uv, uv) < 1.0) {
        int n;
        Tiling T = makeTiling(7.0, 3.0, -1);
        vec2 f = fold(uv, T, n);
        col = (n % 2 == 0) ? vec3(0.16, 0.16, 0.2) : vec3(0.13, 0.13, 0.17);
        if (abs(uv.y) < px) col = vec3(1.0);                                  // L
        vec2 C; float r;
        lineToEdge(P, vec2(1.0, 0.0), C, r);
        if (distToLine(uv, C, r) < px) col = vec3(1.0, 0.85, 0.2);
        lineToEdge(P, vec2(-1.0, 0.0), C, r);
        if (distToLine(uv, C, r) < px) col = vec3(1.0, 0.85, 0.2);
        float a = 0.25 * time;                                                // the turning line
        lineThrough(P, vec2(cos(a), sin(a)), C, r);
        if (distToLine(uv, C, r) < 1.5 * px) col = meetsL(C, r) ? vec3(1.0, 0.3, 0.25) : vec3(0.3, 1.0, 0.45);
        if (length(uv - P) < 3.0 * px) col = vec3(1.0);
    }
    if (abs(length(uv) - 1.0) < 0.004) col = vec3(0.6);
    fragColor = vec4(col, 1.0);
}
