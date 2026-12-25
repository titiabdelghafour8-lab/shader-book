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

// ---- Six diseases. Each tile takes its pixel's place in the tile (q, 0..1 up, 0..2 cx across) and
// whether to cure it. ----
float cx = 0.6;                                               // the tile's middle, across; main sets it

// The pcg hash (Jarzynski and Olano, as Nathan Reed gives it): integers in, well-mixed integers out.
uint pcg(uint v) {
    uint state = v * 747796405u + 2891336453u;
    uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return (word >> 22u) ^ word;
}
float random01(vec2 frag) { return float(pcg(uint(frag.x) + pcg(uint(frag.y)))) / 4294967295.0; }

// 1. Banding: a dark gradient has only a few of the 256 output levels to spread over many pixels, and
// you see each step. Cure: add a different tiny random amount to each pixel (dither), less than a level.
// The steps are faint on most screens, so this tile rounds to 256 levels itself, as the screen will, then
// multiplies the contrast by 8 so that you can't miss them.
vec3 banding(vec2 q, bool cure) {
    float v = 0.1 + 0.04 * smoothstep(0.0, 1.0, 1.0 - 0.8 * length(q - vec2(cx, 0.2)));
    if (cure) v += (random01(gl_FragCoord.xy) - 0.5) / 255.0;
    v = floor(v * 255.0 + 0.5) / 255.0;                        // what an 8-bit screen keeps
    v = 0.1 + 8.0 * (v - 0.1);                                // more contrast, to see it
    return vec3(v, v * 1.1, v * 1.5);
}

// 2. Acne: a point found on a plane is, after rounding, a hair above or below it; its shadow ray then
// hits the very plane it starts on, at random. Cure: start the shadow ray a little off the surface.
vec3 acne(vec2 q, bool cure) {
    vec3 ro = vec3(0.0, 1.0, 3.0), rd = normalize(vec3(q.x - cx, q.y - 0.75, -1.2));
    vec3 n = normalize(vec3(0.1, 1.0, 0.13)), l = normalize(vec3(-0.6, 0.5, -0.3));
    float t = -dot(n, ro) / dot(n, rd);
    if (t < 0.0) return vec3(0.5, 0.6, 0.8);
    vec3 p = ro + t * rd;
    vec3 o = cure ? p + 1e-3 * n : p;
    bool shadow = false;
    float tp = -dot(n, o) / dot(n, l);                       // the plane itself
    if (tp > 0.0) shadow = true;
    vec3 c = vec3(0.0, 0.25, -0.6), oc = o - c;               // a ball, radius 0.25
    float b = dot(oc, l), h = b * b - dot(oc, oc) + 0.0625;
    if (h > 0.0 && -b - sqrt(h) > 0.0) shadow = true;
    return vec3(0.75, 0.7, 0.6) * (shadow ? 0.25 : 0.25 + 0.75 * max(dot(n, l), 0.0));
}

// 3. NaN: pow(x, y) is undefined for x < 0. A highlight written pow(dot(r, v), 30.0) gives NaN wherever the
// reflection points away from the eye, and NaN shows as whatever the GPU likes. Cure: max(dot(r, v), 0.0).
vec3 nan(vec2 q, bool cure) {
    vec2 c = q - vec2(cx, 0.5);
    float r2 = dot(c, c) / 0.16;
    if (r2 > 1.0) return vec3(0.2);
    vec3 n = vec3(c / 0.4, sqrt(1.0 - r2)), l = normalize(vec3(0.5, 0.6, 0.6)), v = vec3(0.0, 0.0, 1.0);
    vec3 r = reflect(-l, n);
    float rv = dot(r, v);
    float spec = pow(cure ? max(rv, 0.0) : rv, 30.0);
    return vec3(0.2, 0.4, 0.8) * (0.15 + 0.85 * max(dot(n, l), 0.0)) + vec3(spec);
}

// 4. The seam: stripes around a center, by angle. fwidth measures how fast the angle changes between
// neighbors, to blur each stripe's edge by one pixel. Where atan jumps from one turn back to 0, fwidth
// sees a whole turn in one pixel, blurs everything there, and draws a line. Cure (Tarini): measure the
// angle twice, once with its jump moved half a turn away, and keep the smaller change. (So that each half
// of the tile shows a jump, the cured half turns its angle half a turn: same stripes, jump on its side.)
vec3 seam(vec2 q, bool cure) {
    vec2 c = q - vec2(cx, 0.5);
    float u = (cure ? atan(-c.y, -c.x) : atan(c.y, c.x)) / 6.2831853 + 0.5;   // 0..1 around
    float w = fwidth(u);
    if (cure) w = min(w, fwidth(fract(u + 0.5)));
    float x = u * 16.0, wx = 16.0 * w;
    float s = smoothstep(-0.5 * wx, 0.5 * wx, abs(fract(x) - 0.5) - 0.25);
    float ring = smoothstep(0.42, 0.41, length(c)) * smoothstep(0.1, 0.11, length(c));
    return mix(vec3(0.15), mix(vec3(0.95, 0.85, 0.3), vec3(0.6, 0.15, 0.1), s), ring);
}

// 5. Far coordinates: value noise at p = q * 6 + 3000000. Between 2^21 and 2^22, floats are 1/4 apart,
// so p moves in steps of 1/4, a dozen pixels each. Cure: take the million off first; noise doesn't care
// where it starts, only that neighbors stay neighbors.
float lattice(vec2 i) { return float(pcg(uint(int(i.x) & 65535) + pcg(uint(int(i.y) & 65535)))) / 4294967295.0; }
float valueNoise(vec2 p) {
    vec2 i = floor(p), f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(lattice(i), lattice(i + vec2(1, 0)), f.x), mix(lattice(i + vec2(0, 1)), lattice(i + vec2(1, 1)), f.x), f.y);
}
vec3 far(vec2 q, bool cure) {
    vec2 p = cure ? q * 6.0 : q * 6.0 + 3000000.0;
    float v = 0.5 * valueNoise(p) + 0.25 * valueNoise(2.0 * p + 7.0) + 0.125 * valueNoise(4.0 * p + 13.0);
    return mix(vec3(0.1, 0.25, 0.15), vec3(0.75, 0.85, 0.5), v);
}

// 6. Moire: a checkered floor toward the horizon. Far away, one pixel covers many squares; picking one point
// per pixel gives false patterns. Cure: average the checkers over the pixel's footprint, exactly: the
// average of a square wave over a window is a difference of its integral, a triangle wave.
float tri(float x) { return 1.0 - abs(mod(x, 2.0) - 1.0); }  // integral of the wave +1 on [0,1), -1 on [1,2)
vec3 moire(vec2 q, bool cure) {
    vec3 rd = normalize(vec3(q.x - cx, q.y - 0.75, -1.0));
    if (rd.y > -0.01) return vec3(0.6, 0.7, 0.85);
    vec2 g = vec2(0.0, 0.0) + rd.xz * (1.0 / -rd.y) * 2.0;     // floor 1 below the eye, squares of 1/2
    float k;
    if (!cure) k = mod(floor(g.x) + floor(g.y), 2.0);
    else {
        vec2 w = fwidth(g) + 1e-4;
        vec2 a = (tri(g.x + 0.5 * w.x) - tri(g.x - 0.5 * w.x)) / w.x * vec2(1.0, 0.0)
               + (tri(g.y + 0.5 * w.y) - tri(g.y - 0.5 * w.y)) / w.y * vec2(0.0, 1.0);
        k = 0.5 - 0.5 * a.x * a.y;
    }
    return vec3(0.15 + 0.7 * k);
}


// The catalog: six diseases, numbered as in the chapter's table. In each tile, the left half is sick
// and the right half cured; the two halves see the same thing.
void main(void) {
    vec2 tile = resolution / vec2(3.0, 2.0);
    ivec2 id = ivec2(gl_FragCoord.xy / tile);
    vec2 local = gl_FragCoord.xy - tile * vec2(id);
    vec2 q = local / tile.y;                                  // 0..1 up, 0..1.4 or so across
    bool cure = local.x > 0.5 * tile.x;
    cx = 0.5 * tile.x / tile.y;
    int k = (1 - id.y) * 3 + id.x;                            // 0..5, reading order
    vec3 col = k == 0 ? banding(q, cure) : k == 1 ? acne(q, cure) : k == 2 ? nan(q, cure)
             : k == 3 ? seam(q, cure) : k == 4 ? far(q, cure) : moire(q, cure);
    if (abs(local.x - 0.5 * tile.x) < 0.75) col = vec3(0.0);  // sick | cured
    if (local.x < 1.5 || local.y < 1.5) col = vec3(1.0);      // tiles
    float s = max(2.0, floor(resolution.y / 100.0));
    vec2 at = tile * vec2(id) + vec2(2.0 * s, tile.y - 7.0 * s);
    if (length(gl_FragCoord.xy - at - vec2(1.5, 2.5) * s) < 4.0 * s) col = vec3(0.0);
    col = mix(col, vec3(1.0), printNumber(gl_FragCoord.xy, at, s, float(k + 1), 0));
    fragColor = vec4(col, 1.0);
}
