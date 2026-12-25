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

// ---- A network that learns a shape: 12 neurons sigmoid(w . p + b), then sigmoid(sum of v h + c) ----
// The 49 numbers live in row 0 of the state picture: columns 0-11 the w's x, 12-23 their y, 24-35 the b's,
// 36-47 the v's, 48 c. Rows 1 and 2: Adam's running averages. Pixel (0, 3): the steps; (1, 3): the share of
// training points on the wrong side.
const int H = 12, NP = 49;
uniform sampler2D state;           // KodeLife: a Previous Render Pass parameter pointed at the state pass
float W(int i) { return texelFetch(state, ivec2(i, 0), 0).r; }
float sigmoid(float z) { return 1.0 / (1.0 + exp(-z)); }
float network(vec2 p) {
    float s = W(48);
    for (int j = 0; j < H; j++) s += W(36 + j) * sigmoid(W(j) * p.x + W(12 + j) * p.y + W(24 + j));
    return sigmoid(s);
}
// The shape to learn: a crescent, inside one circle and outside another.
float target(vec2 p) { return (length(p) < 0.38 && length(p - vec2(0.17, 0.1)) > 0.3) ? 1.0 : 0.0; }
// The 1000 training points: a 40 x 25 grid over the picture, from (-0.8, -0.5) to (0.8, 0.5).
vec2 trainingPoint(int k) { return vec2((float(k % 40) + 0.5) / 40.0 * 1.6 - 0.8, (float(k / 40) + 0.5) / 25.0 - 0.5); }
// The network's answer, from black (0) to white (1), the crescent's outline in orange, and each neuron's line
// (where w . p + b = 0) faintly. Printed: steps, and the share of training points still on the wrong side.
void main(void) {
    vec2 p = (gl_FragCoord.xy - 0.5 * resolution) / resolution.y;
    float px = 1.0 / resolution.y;
    vec3 col = vec3(0.1 + 0.8 * network(p));
    for (int j = 0; j < H; j++) {
        vec2 w = vec2(W(j), W(12 + j));
        float d = abs(dot(w, p) + W(24 + j)) / length(w);
        col = mix(col, vec3(0.3, 0.55, 1.0), 0.5 * smoothstep(1.5 * px, 0.0, d));
    }
    float e = min(abs(length(p) - 0.38), abs(length(p - vec2(0.17, 0.1)) - 0.3));
    bool edge = (length(p) < 0.39 && length(p - vec2(0.17, 0.1)) > 0.29);
    if (edge && e < 1.5 * px) col = vec3(1.0, 0.55, 0.15);
    float s = max(2.0, floor(resolution.y / 180.0));
    col = label(col, gl_FragCoord.xy, vec2(2.0 * s, resolution.y - 8.0 * s), s, texelFetch(state, ivec2(0, 3), 0).r, 0);
    col = label(col, gl_FragCoord.xy, vec2(2.0 * s, resolution.y - 16.0 * s), s, texelFetch(state, ivec2(1, 3), 0).r, 3);
    fragColor = vec4(col, 1.0);
}
