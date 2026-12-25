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

// uses kit.part
// A zoom of a billion billion into the Mandelbrot set, at c0 = i. Left: plain floats, c = c0 + offset; once
// the offset is smaller than the gap between floats near 1 (zoom past about 10^6), pixels merge into blocks.
// Right: perturbation. The orbit of c0 itself is known exactly: 0, i, -1+i, -i, -1+i, -i, ... Each pixel
// follows only its difference d from that orbit, a small number that floats hold well at any size:
//     z = Z + d,   z' = z^2 + c   gives   d' = 2 Z d + d^2 + dc.
// The view turns by 45 degrees each time it grows by 4 sqrt(2), the factor by which the set near i repeats
// (Tan Lei, 1990), so that the zoom looks like an endless dive. Top left: log10 of the zoom.
vec2 cmul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }
vec2 Zref(int n) { return n == 0 ? vec2(0.0) : n == 1 ? vec2(0.0, 1.0) : (n % 2 == 0 ? vec2(-1.0, 1.0) : vec2(0.0, -1.0)); }

vec3 palette(float n) { return 0.5 + 0.5 * cos(6.2831853 * (0.04 * n + vec3(0.0, 0.15, 0.3))); }

// Smooth escape count: past the escape radius, |z| squares at each step, so log2(log|z|) grows by 1 per
// step; subtracting it makes the count continuous.
float smoothCount(int n, vec2 z) { return float(n) + 1.0 - log2(log(length(z))); }

void main(void) {
    const int MAXIT = 600;
    float L = log(4.0 * sqrt(2.0));                            // log of the repeating factor
    float s = mod(time, 46.0) * 0.9;                           // log of the zoom: 0 to 41.4 (10^18)
    float scale = 1.6 * exp(-s);                               // half the view's height
    float ang = -s / L * 0.7853982;                            // 45 degrees per factor 4 sqrt(2)
    bool right = gl_FragCoord.x > 0.5 * resolution.x;
    float half_ = 0.5 * resolution.x;
    vec2 uv = (vec2(mod(gl_FragCoord.x, half_), gl_FragCoord.y) - 0.5 * vec2(half_, resolution.y)) / (0.5 * resolution.y);
    vec2 dc = scale * vec2(cos(ang) * uv.x - sin(ang) * uv.y, sin(ang) * uv.x + cos(ang) * uv.y);
    vec3 col = vec3(0.0);
    if (!right) {                                              // plain floats
        vec2 c = vec2(0.0, 1.0) + dc, z = vec2(0.0);
        for (int n = 0; n < MAXIT; n++) {
            z = cmul(z, z) + c;
            if (dot(z, z) > 65536.0) { col = palette(smoothCount(n, z)); break; }
        }
    } else {                                                   // perturbation
        vec2 d = vec2(0.0);
        int m = 0;                                             // where we are on the reference orbit
        for (int n = 0; n < MAXIT; n++) {
            d = 2.0 * cmul(Zref(m), d) + cmul(d, d) + dc;
            m++;
            vec2 z = Zref(m) + d;
            if (dot(z, z) > 65536.0) { col = palette(smoothCount(n, z)); break; }
            // When the full z comes closer to 0 than d is, d is no longer small: restart the reference at
            // its beginning, Z = 0, with d = z.
            if (dot(z, z) < dot(d, d)) { d = z; m = 0; }
        }
    }
    if (abs(gl_FragCoord.x - half_) < 1.0) col = vec3(1.0);
    float sz = max(2.0, floor(resolution.y / 100.0));
    col = label(col, gl_FragCoord.xy, vec2(2.0 * sz, resolution.y - 7.0 * sz), sz, s / log(10.0), 1);
    fragColor = vec4(col, 1.0);
}
