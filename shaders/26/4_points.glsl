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

// The share of the square below the line y = 0.3 + 0.4 x, which is 0.5, from three kinds of points.
// Orange: random. Yellow: stratified, each frame's 16 points one in each cell of a 4 x 4 grid.
// Blue: the R2 sequence, point n at (n a1, n a2) wrapped around, shifted at random for each estimator.
const int CURVES = 3;
const int M = 16;
float truth(int c) { return 0.5; }
float sigma(int c) { return c == 0 ? 1.0 : 0.0; }    // a random point is worth 1 or 0, half the time each
// R2: a1 = 1/g, a2 = 1/g^2, g = 1.3247... the root of g^3 = g + 1, as 32-bit fractions: wrapping
// around 2^32 is taking the fractional part, exactly
vec2 r2(int n, int who) {
    uvec2 shift = uvec2(pcg(uint(who) * 2u), pcg(uint(who) * 2u + 1u));
    uvec2 v = uint(n) * uvec2(3242174889u, 2447445414u) + shift;
    return vec2(v >> 8u) / 16777216.0;
}
vec2 point(int c, int who, int k) {
    if (c == 0) return vec2(rand(who, k, 0), rand(who, k, 1));
    if (c == 1) { int j = k % 16; return (vec2(j % 4, j / 4) + vec2(rand(who, k, 0), rand(who, k, 1))) / 4.0; }
    return r2(k, who);
}
float sampleValue(int c, int who, int k) { vec2 p = point(c, who, k); return p.y < 0.3 + 0.4 * p.x ? 1.0 : 0.0; }
vec3 curveColor(int c) { return c == 0 ? vec3(1.0, 0.6, 0.2) : c == 1 ? vec3(0.95, 0.9, 0.3) : vec3(0.45, 0.65, 1.0); }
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
    // left: the first 256 points of each kind: random and stratified above, R2 below
    float s = 0.36 * resolution.y;
    for (int c = 0; c < 3; c++) {
        vec2 lo = (c == 0 ? vec2(0.06, 0.52) : c == 1 ? vec2(0.48, 0.52) : vec2(0.27, 0.1)) * resolution.y;
        vec2 q = (p - lo) / s;
        if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) continue;
        col = q.y < 0.3 + 0.4 * q.x ? vec3(0.16, 0.18, 0.24) : vec3(0.11, 0.12, 0.15);
        int shown = min((f + 1) * M, 256);
        for (int k = 0; k < 256; k++) {
            if (k >= shown) break;
            float r = length((point(c, 0, k) - q) * s);
            col = mix(col, curveColor(c), 1.0 - clamp(r - 1.2, 0.0, 1.0));
        }
    }
    col = plot(p, vec2(0.95 * resolution.y, 0.12 * resolution.y), vec2(resolution.x - 0.04 * resolution.y, 0.92 * resolution.y), col);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
