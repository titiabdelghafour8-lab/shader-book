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

// ---- Soft blobs that learn a photo: the state picture's layout, shared by all the passes ----
// 256 blobs. Blob g lives in column g: row 0 holds (x, y, log of size 1, log of size 2), row 1 (angle, red,
// green, blue); rows 2 and 3 their gradients; rows 4, 5 and 6, 7 Adam's two running averages. Rows 8 to 71,
// columns 0 to 95: the training picture's residual (what the blobs draw minus the photo). Pixel (0, 72): the
// frame counter; pixel (1, 72): the mean squared error. The pass must be at least 256 x 73 pixels.
// Positions are in units of the picture's height, y up: the picture runs from (0, 0) to (1.5, 1).
const int G = 256, TW = 96, TH = 64, ROW_IMAGE = 8, ROW_INFO = 72;
uniform sampler2D state;           // KodeLife: a Previous Render Pass parameter pointed at the state pass
vec4 S(int x, int y) { return texelFetch(state, ivec2(x, y), 0); }

// Blob g's weight at the point p, exp(-q/2), and the pieces the gradients need: u, p - center in the blob's
// own axes, and a = (1 / size1^2, 1 / size2^2).
float blob(vec2 p, vec4 A, float angle, out vec2 u, out vec2 a) {
    vec2 d = p - A.xy;
    float c = cos(angle), s = sin(angle);
    u = vec2(c * d.x + s * d.y, -s * d.x + c * d.y);
    a = exp(-2.0 * A.zw);
    return exp(-0.5 * dot(u * u, a));
}
// What all the blobs draw at p.
vec3 blobs(vec2 p) {
    vec3 sum = vec3(0.0); vec2 u, a;
    for (int g = 0; g < G; g++) { vec4 B = S(g, 1); sum += B.yzw * blob(p, S(g, 0), B.x, u, a); }
    return sum;
}
// Medium: the blobs that can only change color. Same display as 5_train.
// A photo rebuilt from 256 soft blobs, trained on your GPU. The state pass does the training; this one only
// draws the blobs, at full size, with the photo in the corner. Printed: the training steps so far, and the
// typical error of the training picture, in levels out of 255.
uniform sampler2D photo;           // the same Texture 2D parameter as the state pass
void main(void) {
    // the picture's 1.5 x 1 frame, fit in the window
    float scale = min(resolution.x / 1.5, resolution.y);
    vec2 p = (gl_FragCoord.xy - 0.5 * (resolution - scale * vec2(1.5, 1.0))) / scale;
    vec3 col = vec3(0.05);
    if (p.x >= 0.0 && p.x <= 1.5 && p.y >= 0.0 && p.y <= 1.0) col = clamp(blobs(p), 0.0, 1.0);
    // the photo, small, in the bottom left corner
    vec2 q = gl_FragCoord.xy / (0.22 * resolution.y);
    if (q.x < 1.5 && q.y < 1.0) {
        ivec2 size = textureSize(photo, 0);
        col = texelFetch(photo, ivec2(q.x / 1.5 * float(size.x), (1.0 - q.y) * float(size.y)), 0).rgb;
    }
    float s = max(2.0, floor(resolution.y / 180.0));
    col = label(col, gl_FragCoord.xy, vec2(2.0 * s, resolution.y - 8.0 * s), s, floor(S(0, ROW_INFO).x / 3.0), 0);
    col = label(col, gl_FragCoord.xy, vec2(2.0 * s, resolution.y - 16.0 * s), s, 255.0 * sqrt(S(1, ROW_INFO).x), 1);
    fragColor = vec4(col, 1.0);
}
