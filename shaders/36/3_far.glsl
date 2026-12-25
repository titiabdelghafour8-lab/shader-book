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


// The same little scene, a ball and a ring on a checkered floor, built far from the origin, at x = z = O.
// Left: everything in world coordinates, as you'd write it: the ray starts at O + camera, the scene
// subtracts O to find its shapes. Right: the same, but the subtraction is done before the ray exists: the
// ray starts at the camera, near 0. O doubles every second, from 64 to about 2 million, then starts again.
// Top left: O.
float keep(float v) { return max(v, -1e30 - time); }        // hides sums from the compiler's algebra
vec3 keep(vec3 v) { return vec3(keep(v.x), keep(v.y), keep(v.z)); }

float scene(vec3 q) {                                        // q: relative to the scene's center
    float ball = length(q - vec3(-0.7, 0.8, 0.0)) - 0.8;
    vec3 r = q - vec3(1.0, 0.75, 0.3);
    float ring = length(vec2(length(r.xy) - 0.6, r.z)) - 0.15;
    return min(min(ball, ring), q.y);
}

vec3 render(vec3 ro, vec3 rd, vec3 O) {                      // O: where the scene is, in the ray's coordinates
    float t = 0.0;
    for (int i = 0; i < 120; i++) {
        float d = scene(keep(ro + t * rd) - O);
        if (d < 1e-3) break;
        t += d;
        if (t > 40.0) return vec3(0.55, 0.7, 0.9);
    }
    vec3 p = keep(ro + t * rd);
    vec2 e = vec2(1e-3, 0.0);
    vec3 n = normalize(vec3(scene(keep(p + e.xyy) - O) - scene(keep(p - e.xyy) - O),
                            scene(keep(p + e.yxy) - O) - scene(keep(p - e.yxy) - O),
                            scene(keep(p + e.yyx) - O) - scene(keep(p - e.yyx) - O)));
    vec3 q = p - O;
    vec3 base = q.y < 1e-2 ? vec3(0.35 + 0.3 * mod(floor(q.x) + floor(q.z), 2.0)) : vec3(0.85, 0.5, 0.3);
    float light = max(dot(n, normalize(vec3(0.5, 1.0, 0.3))), 0.0);
    return base * (0.25 + 0.75 * light);
}

void main(void) {
    float half_ = 0.5 * resolution.x;
    bool left = gl_FragCoord.x < half_;
    vec2 uv = (vec2(mod(gl_FragCoord.x, half_), gl_FragCoord.y) - 0.5 * vec2(half_, resolution.y)) / resolution.y;
    float O = exp2(6.0 + floor(mod(time, 16.0)));
    vec3 Ov = vec3(O, 0.0, O);
    vec3 cam = vec3(0.3, 1.6, 4.0);                          // the camera, relative to the scene
    vec3 fw = normalize(vec3(0.0, 0.7, 0.0) - cam);
    vec3 rt = normalize(cross(fw, vec3(0.0, 1.0, 0.0)));
    vec3 rd = normalize(fw + uv.x * rt + uv.y * cross(rt, fw));
    vec3 col = left ? render(keep(Ov + cam), rd, Ov)          // world coordinates
                    : render(cam, rd, vec3(0.0));             // relative to the scene
    if (abs(gl_FragCoord.x - half_) < 1.0) col = vec3(0.0);
    float s = max(2.0, floor(resolution.y / 120.0));
    col = label(col, gl_FragCoord.xy, vec2(2.0 * s, resolution.y - 7.0 * s), s, O, 0);
    fragColor = vec4(col, 1.0);
}
