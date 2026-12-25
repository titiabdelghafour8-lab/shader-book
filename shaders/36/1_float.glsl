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


// Zooming into the number line. Four bands, from the bottom: near 1, near 100, near 10000, near 1000000.
// In each band, x goes across a window of width D starting at X0, and the curve shows
// ((X0 + x) - X0) / D: exactly a diagonal, on paper. With floats, X0 + x is rounded to the nearest number
// the float can hold, and the diagonal becomes a staircase, one step per float. D shrinks by half every
// second, over 16 seconds, then starts again. Labels: X0 at the left of each band; the zoom, 1/D, at the top right.
// A compiler that knows algebra rewrites (X0 + x) - X0 as x, and the staircase vanishes: it did on my
// computer. keep() hides the sum from that algebra: max with a number no sum here reaches leaves the
// value as it is, but the compiler can't see through it. (It could, one day: if your bands show no
// steps, that is what happened.)
float keep(float v) { return max(v, -1e30 - time); }

void main(void) {
    int band = int(4.0 * gl_FragCoord.y / resolution.y);
    float bandH = resolution.y / 4.0;
    float yIn = (gl_FragCoord.y - bandH * float(band)) / bandH;        // 0..1 inside the band
    float X0 = band == 0 ? 1.0 : band == 1 ? 100.0 : band == 2 ? 10000.0 : 1000000.0;
    float D = exp2(-floor(mod(time, 16.0)));
    float x = gl_FragCoord.x / resolution.x * D;
    float y = (keep(X0 + x) - X0) / D;                                 // the diagonal, through floats

    // Draw the curve: distance from this pixel's height to y, in pixels, at this column.
    float dy = abs(yIn - (0.1 + 0.8 * y)) * bandH;
    vec3 col = vec3(0.08 + 0.03 * float(band));
    col = mix(col, vec3(0.25), step(abs(yIn - (0.1 + 0.8 * gl_FragCoord.x / resolution.x)) * bandH, 0.5));   // the true diagonal, gray
    col = mix(col, vec3(1.0, 0.75, 0.2), smoothstep(1.5, 0.5, dy));
    // the vertical risers of the staircase: where this column's y and the next column's y differ
    float yNext = (keep(X0 + (gl_FragCoord.x + 1.0) / resolution.x * D) - X0) / D;
    float lo = 0.1 + 0.8 * min(y, yNext), hi = 0.1 + 0.8 * max(y, yNext);
    if (yIn > lo && yIn < hi) col = vec3(1.0, 0.75, 0.2);
    if (abs(yIn - 1.0) * bandH < 1.0) col = vec3(0.4);                  // a line between bands

    float s = max(2.0, floor(resolution.y / 120.0));
    col = label(col, gl_FragCoord.xy, vec2(2.0 * s, bandH * float(band) + bandH - 8.0 * s), s, X0, 0);
    vec2 corner = vec2(resolution.x - 26.0 * s, resolution.y - 7.0 * s);
    col = label(col, gl_FragCoord.xy, corner, s, 1.0 / D, 0);         // the zoom: the window is 1/zoom wide
    fragColor = vec4(col, 1.0);
}
