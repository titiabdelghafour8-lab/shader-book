#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;     // KodeLife's Previous Frame, at RGBA 32F: this shader's own last picture
out vec4 fragColor;

// random numbers: a hash of three numbers (PCG), then a float in [0, 1)
uint pcg(uint v) {
    uint s = v * 747796405u + 2891336453u;
    uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
    return (w >> 22u) ^ w;
}
float rand(int a, int b, int c) {
    return float(pcg(uint(a) ^ pcg(uint(b) ^ pcg(uint(c)))) >> 8u) / 16777216.0;
}

// The integral of f(x) = exp(-x / A) from 0 to 1: almost all of it lies near 0.
// Orange: x uniform. Green: x drawn from p(x), proportional to exp(-x / B) with B = 0.1, a bit wider
// than f. Red: the same with B = 0.02, narrower than f. Each sample is worth f(x) / p(x).
const int CURVES = 3;
const int M = 16;
const float A = 0.05;
float bOf(int c) { return c == 1 ? 0.1 : 0.02; }
float truth(int c) { return A * (1.0 - exp(-1.0 / A)); }
// sigma^2 = integral of f^2 / p, minus the truth squared (worked out in the text)
float sigma(int c) {
    float I = truth(c), m2;
    if (c == 0) m2 = 0.5 * A * (1.0 - exp(-2.0 / A));
    else {
        float b = bOf(c), C = b * (1.0 - exp(-1.0 / b)), k = 1.0 / b - 2.0 / A;
        m2 = C * (exp(k) - 1.0) / k;
    }
    return sqrt(m2 - I * I) / I;
}
float sampleValue(int c, int who, int k) {
    float u = rand(who, k, 0);
    if (c == 0) return exp(-u / A);                                     // p = 1
    float b = bOf(c), C = 1.0 - exp(-1.0 / b);
    float x = -b * log(1.0 - u * C);                                    // the inverse of p's running total
    float px = exp(-x / b) / (b * C);
    return exp(-x / A) / px;
}
vec3 curveColor(int c) { return c == 0 ? vec3(1.0, 0.6, 0.2) : c == 1 ? vec3(0.4, 0.85, 0.5) : vec3(1.0, 0.35, 0.35); }
// ---- Watching estimates converge ----
// The bottom rows of the picture are memory. Row 0 holds 256 independent estimators, split among the
// curves: each pixel keeps (sum of samples, number of samples). Every frame, each one adds M samples.
// Row 1 + c remembers curve c's error, measured over its estimators, at 256 places along the N axis.
// Pixel (256, 0) counts the frames. After FRAMES frames, everything starts again.
const int FRAMES = 1200;                 // 20 seconds at 60 frames per second

int frameCount() { return int(texelFetch(prevFrame, ivec2(256, 0), 0).r); }
int perCurve() { return 256 / CURVES; }
// where along the plot's N axis frame f falls: 0 to 255, logarithmically
float logPlace(int f) { return 255.0 * log(float(f + 1)) / log(float(FRAMES)); }

// the error of curve c: the root mean square, over its estimators, of (estimate - truth) / truth
float rmsError(int c) {
    float s = 0.0;
    int n = perCurve();
    for (int i = 0; i < n; i++) {
        vec4 m = texelFetch(prevFrame, ivec2(c * n + i, 0), 0);
        float e = (m.r / max(m.g, 1.0) - truth(c)) / truth(c);
        s += e * e;
    }
    return sqrt(s / float(n));
}

// one frame of memory; returns false for pixels that aren't memory
bool updateMemory(ivec2 px, int f, out vec4 o) {
    bool restart = f >= FRAMES - 1 || f < 0;
    if (px.y == 0 && px.x == 256) { o = vec4(restart ? 0.0 : float(f + 1)); return true; }
    if (px.y == 0 && px.x < 256) {                          // estimator: add M samples
        if (restart) { o = vec4(0.0); return true; }
        int c = px.x / perCurve();
        vec4 m = texelFetch(prevFrame, px, 0);
        for (int k = 0; k < M; k++) m.r += sampleValue(c, px.x, f * M + k);
        m.g += float(M);
        o = m; return true;
    }
    if (px.y >= 1 && px.y <= CURVES && px.x < 256) {        // history: the error, once enough samples
        vec4 m = texelFetch(prevFrame, px, 0);
        if (restart) m = vec4(0.0);
        else if (px.x == int(logPlace(f - 1))) m = vec4(rmsError(px.y - 1), 1.0, 0.0, 0.0);
        o = m; return true;
    }
    return false;
}

// the plot, in the box lo..hi of the screen: log N across (N = M to M * FRAMES), log error up
// (10^-4 to 10^1). Dots: what was measured. Lines: sigma / sqrt(N), what the theory says.
vec3 plot(vec2 p, vec2 lo, vec2 hi, vec3 col) {
    vec2 q = (p - lo) / (hi - lo);
    if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) return col;
    float px = 1.0 / (hi.x - lo.x), py = 1.0 / (hi.y - lo.y);
    col = vec3(0.09, 0.1, 0.12);
    float n0 = log(float(M)) / log(10.0), n1 = log(float(M * FRAMES)) / log(10.0);
    float logN = mix(n0, n1, q.x), logE = mix(-4.0, 1.0, q.y);
    // grid: every power of ten
    float gx = abs(fract(logN + 0.5) - 0.5) / (px * (n1 - n0)), gy = abs(fract(logE + 0.5) - 0.5) / (py * 5.0);
    col += 0.08 * (1.0 - clamp(min(gx, gy) - 0.5, 0.0, 1.0));
    for (int c = 0; c < CURVES; c++) {
        vec3 cc = curveColor(c);
        // theory: log10(sigma) - logN / 2 (no line when sigma is unknown, given as 0)
        float th = log(sigma(c)) / log(10.0) - 0.5 * logN;
        float slope = -0.5 * (n1 - n0) / 5.0 * (hi.y - lo.y) / (hi.x - lo.x);   // in pixels per pixel
        float dl = abs(logE - th) / 5.0 * (hi.y - lo.y) / sqrt(1.0 + slope * slope);
        if (sigma(c) > 0.0) col = mix(col, 0.6 * cc, 1.0 - clamp(dl - 0.5, 0.0, 1.0));
        // measured: one dot per history pixel
        float hx = q.x * 255.0;
        for (int dx = -1; dx <= 1; dx++) {
            int i = int(hx + 0.5) + dx;
            if (i < 0 || i > 255) continue;
            vec4 m = texelFetch(prevFrame, ivec2(i, 1 + c), 0);
            if (m.g < 0.5) continue;
            vec2 d = vec2((float(i) / 255.0 - q.x) / px, (log(max(m.r, 1e-9)) / log(10.0) - logE) / (5.0 * py));
            col = mix(col, cc, 1.0 - clamp(length(d) - 1.5, 0.0, 1.0));
        }
    }
    return col;
}

void main(void) {
    ivec2 px = ivec2(gl_FragCoord.xy);
    int f = frameCount();
    vec4 o;
    if (updateMemory(px, f, o)) { fragColor = o; return; }
    vec2 p = gl_FragCoord.xy;
    vec3 col = vec3(0.05, 0.055, 0.07);
    // left: f divided by its integral (white), and the three densities, x from 0 to 0.3
    vec2 lo = vec2(0.06, 0.12) * resolution.y, hi = vec2(0.86, 0.92) * resolution.y;
    vec2 q = (p - lo) / (hi - lo);
    if (q.x >= 0.0 && q.x <= 1.0 && q.y >= 0.0 && q.y <= 1.0) {
        col = vec3(0.09, 0.1, 0.12);
        float x = 0.3 * q.x, top = 1.0 / 0.02;                          // heights up to 50
        float w = hi.y - lo.y, dx = 0.3 / (hi.x - lo.x);
        for (int c = -1; c < 3; c++) {
            float y0, y1;                                               // the curve at x and x + dx
            if (c == -1) { y0 = exp(-x / A) / truth(0); y1 = exp(-(x + dx) / A) / truth(0); }
            else if (c == 0) { y0 = 1.0; y1 = 1.0; }
            else { float b = bOf(c), C = b * (1.0 - exp(-1.0 / b)); y0 = exp(-x / b) / C; y1 = exp(-(x + dx) / b) / C; }
            float slope = (y1 - y0) / top * w;                         // pixels up per pixel across
            float d = abs(q.y - y0 / top) * w / sqrt(1.0 + slope * slope);
            vec3 cc = c == -1 ? vec3(0.95) : curveColor(c);
            col = mix(col, cc, 1.0 - clamp(d - 0.7, 0.0, 1.0));
        }
    }
    col = plot(p, vec2(0.95 * resolution.y, 0.12 * resolution.y), vec2(resolution.x - 0.04 * resolution.y, 0.92 * resolution.y), col);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
