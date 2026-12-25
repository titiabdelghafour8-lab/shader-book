#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;     // KodeLife's Previous Frame, at RGBA 32F: this shader's own last picture
out vec4 fragColor;

// The state of the world lives in a few pixels of the last picture, read exactly as written.
vec4 past(int i, int j) { return texelFetch(prevFrame, ivec2(i, j), 0); }
// Start again on the first frames, and whenever the picture was cleared (a resize, say): the top-right
// pixel keeps a mark, 7 in its alpha, that a cleared picture doesn't have.
bool starting() { return time < 0.1 || past(int(resolution.x) - 1, int(resolution.y) - 1).a != 7.0; }
vec4 marked(vec4 o) {                          // call last: puts the mark in the top-right pixel
    if (gl_FragCoord.x > resolution.x - 1.0 && gl_FragCoord.y > resolution.y - 1.0) o.a = 7.0;
    return o;
}
// shapes, antialiased over aa: 1 inside, 0 outside
float disk(vec2 p, vec2 c, float r, float aa) { return clamp((r - length(p - c)) / aa + 0.5, 0.0, 1.0); }
float segment(vec2 p, vec2 a, vec2 b) {        // distance from p to the segment ab
    vec2 pa = p - a, ba = b - a;
    return length(pa - ba * clamp(dot(pa, ba) / max(dot(ba, ba), 1e-12), 0.0, 1.0));
}
float line(float d, float w, float aa) { return clamp((w - d) / aa + 0.5, 0.0, 1.0); }

// The sun and its eight planets, pulling on each other, starting where they stood on 1 January 2000.
// Units: astronomical units (au), days, and masses of the sun. Then G times the sun's mass is k^2,
// with k = 0.01720209895, Gauss's constant. The orbits are flattened into one plane (they are tilted
// by a few degrees at most). Distances are shown on a logarithmic scale, so that Mercury and Neptune
// both fit: the circles mark 0.5, 1, 2, 5, 10, 20 and 40 au.
// Memory: body i (0 is the sun) has its position in pixel (i, 0) and its velocity in (i, 1).
// Each of these 18 pixels replays all nine bodies, SUB steps of DT days per frame: kick, drift, kick.
const int N = 9;
const float K2 = 0.01720209895 * 0.01720209895;
const float DT = 0.5;                      // days per step
const int SUB = 8;                         // 4 days per frame, 240 days per second
const float KEEP = 0.997;

// J2000 elements (JPL, "Approximate positions of the planets", table 1): semi-major axis a (au),
// eccentricity e, mean longitude L and longitude of perihelion w (degrees); masses (NASA, 10^24 kg)
const float A[8] = float[8](0.38709927, 0.72333566, 1.00000261, 1.52371034, 5.20288700, 9.53667594, 19.18916464, 30.06992276);
const float E[8] = float[8](0.20563593, 0.00677672, 0.01671123, 0.09339410, 0.04838624, 0.05386179, 0.04725744, 0.00859048);
const float L[8] = float[8](252.25032350, 181.97909950, 100.46457166, -4.55343205, 34.39644051, 49.95424423, 313.23810451, -55.12002969);
const float W[8] = float[8](77.45779628, 131.60246718, 102.93768193, -23.94362959, 14.72847983, 92.59887831, 170.95427630, 44.96476227);
const float MKG[8] = float[8](0.330, 4.87, 6.04, 0.642, 1898.0, 568.0, 86.8, 102.0);   // Earth with the Moon
float mass(int i) { return i == 0 ? 1.0 : MKG[i - 1] * 1e24 / 1.989e30; }
const vec3 COLOR[9] = vec3[9](vec3(1.0, 0.85, 0.4), vec3(0.7, 0.65, 0.6), vec3(0.95, 0.8, 0.5), vec3(0.3, 0.6, 1.0),
    vec3(0.95, 0.4, 0.25), vec3(0.9, 0.7, 0.5), vec3(0.9, 0.8, 0.55), vec3(0.55, 0.85, 0.9), vec3(0.35, 0.5, 1.0));

// a planet's place and velocity around the sun, from its elements (Kepler's equation, by Newton)
vec4 fromElements(int p) {
    float a = A[p], e = E[p], w = radians(W[p]);
    float M = radians(L[p] - W[p]), ecc = M;
    for (int i = 0; i < 8; i++) ecc -= (ecc - e * sin(ecc) - M) / (1.0 - e * cos(ecc));
    float n = sqrt(K2 / (a * a * a)), dE = n / (1.0 - e * cos(ecc)), b = a * sqrt(1.0 - e * e);
    vec2 x = vec2(a * (cos(ecc) - e), b * sin(ecc)), v = vec2(-a * sin(ecc), b * cos(ecc)) * dE;
    mat2 R = mat2(cos(w), sin(w), -sin(w), cos(w));
    return vec4(R * x, R * v);
}
void accelerations(vec2 x[N], out vec2 acc[N]) {
    for (int i = 0; i < N; i++) acc[i] = vec2(0.0);
    for (int i = 0; i < N; i++) for (int j = i + 1; j < N; j++) {
        vec2 d = x[j] - x[i];
        float r2 = dot(d, d), f = K2 / (r2 * sqrt(r2));
        acc[i] += f * mass(j) * d; acc[j] -= f * mass(i) * d;
    }
}
// the map: direction kept, distance on a log scale from 0.25 au (the edge of the sun's disk) to 45 au
float logR(float r) { return max(log(r / 0.25) / log(45.0 / 0.25), 0.0); }

void main(void) {
    ivec2 px = ivec2(gl_FragCoord.xy);
    bool start = starting();
    if (px.y < 2 && px.x < N) {
        vec2 x[N], v[N], acc[N];
        if (start) {
            x[0] = vec2(0.0); v[0] = vec2(0.0);
            for (int i = 1; i < N; i++) { vec4 s = fromElements(i - 1); x[i] = s.xy; v[i] = s.zw; }
            // around the center of mass, which stays still
            vec2 cx = vec2(0.0), cv = vec2(0.0); float mt = 0.0;
            for (int i = 0; i < N; i++) { cx += mass(i) * x[i]; cv += mass(i) * v[i]; mt += mass(i); }
            for (int i = 0; i < N; i++) { x[i] -= cx / mt; v[i] -= cv / mt; }
        } else {
            for (int i = 0; i < N; i++) { x[i] = past(i, 0).xy; v[i] = past(i, 1).xy; }
        }
        accelerations(x, acc);
        for (int k = 0; k < SUB; k++) {
            for (int i = 0; i < N; i++) { v[i] += 0.5 * DT * acc[i]; x[i] += DT * v[i]; }   // kick, drift
            accelerations(x, acc);
            for (int i = 0; i < N; i++) v[i] += 0.5 * DT * acc[i];                          // kick
        }
        fragColor = vec4(px.y == 0 ? x[px.x] : v[px.x], 0.0, 1.0);
        return;
    }
    // the picture
    float unit = 0.48 * resolution.y;                  // pixels for the whole log scale
    vec2 p = (gl_FragCoord.xy - 0.5 * resolution) / unit;
    float aa = 1.0 / unit;
    vec3 col = start ? vec3(0.0) : past(px.x, px.y).rgb * KEEP;      // the old picture, fading
    float rings[7] = float[7](0.5, 1.0, 2.0, 5.0, 10.0, 20.0, 40.0);
    for (int i = 0; i < 7; i++) col = max(col, vec3(0.1) * line(abs(length(p) - logR(rings[i])), 0.5 * aa, aa));
    for (int i = 1; i < N; i++) {                      // each planet, seen from the sun, and its last step
        vec2 s = past(i, 0).xy - past(0, 0).xy, u = past(i, 1).xy - past(0, 1).xy;
        vec2 now = normalize(s) * logR(length(s)), before = normalize(s - 4.0 * u) * logR(length(s - 4.0 * u));
        col = max(col, 0.6 * COLOR[i] * line(segment(p, now, before), 1.2 * aa, aa));
        col = max(col, COLOR[i] * disk(p, now, 0.012, aa));
    }
    col = max(col, COLOR[0] * disk(p, vec2(0.0), 0.025, aa));
    fragColor = marked(vec4(col, 1.0));
}
