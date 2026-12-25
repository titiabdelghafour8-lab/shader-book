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

// A rope of 24 beads joined by springs, held at one end by a hand that moves. Each bead obeys
// Newton: its acceleration is the sum of its two springs' pulls, plus gravity, minus a little drag.
// The trick: the whole rope is small, so each of the 24 memory pixels (i, 0) = (x, y, vx, vy) replays
// the whole rope, SUB times per frame, with the same numbers in the same order, and keeps its own bead.
// Every pixel gets the same answer, and the steps can be 16 times smaller than a frame.
const int N = 24;
const float L = 0.05;            // the springs' rest length, meters: a rope 1.2 m long
const float K = 300000.0;        // spring stiffness divided by bead mass, per second squared
const float C = 4.0;             // damping along the spring, per second
const float DRAG = 0.2;          // air, per second
const int SUB = 16;              // steps per frame
const vec2 G = vec2(0.0, -9.8);

vec2 hand(float t) { return vec2(0.55 * sin(1.1 * t), 0.5 + 0.2 * sin(2.2 * t)); }

void main(void) {
    ivec2 px = ivec2(gl_FragCoord.xy);
    bool start = starting();
    float h = 1.0 / (60.0 * float(SUB));
    if (px.y == 0 && px.x < N) {
        vec2 x[N], v[N];
        for (int i = 0; i < N; i++) {
            vec4 s = start ? vec4(hand(time) + vec2(float(i) * L, 0.0), 0.0, 0.0) : past(i, 0);
            x[i] = s.xy; v[i] = s.zw;
        }
        for (int k = 0; k < SUB; k++) {
            float t = time - 1.0 / 60.0 + float(k + 1) * h;
            vec2 a[N];
            for (int i = 0; i < N; i++) a[i] = G - DRAG * v[i];
            for (int i = 0; i + 1 < N; i++) {             // each spring pulls both of its beads
                vec2 d = x[i + 1] - x[i];
                float len = length(d);
                vec2 u = d / len;
                float f = K * (len - L) + C * dot(v[i + 1] - v[i], u);
                a[i] += f * u; a[i + 1] -= f * u;
            }
            for (int i = 1; i < N; i++) { v[i] += h * a[i]; x[i] += h * v[i]; }   // velocity, then position
            vec2 hx = hand(t);
            v[0] = (hx - x[0]) / h; x[0] = hx;           // bead 0 is in the hand
        }
        fragColor = vec4(x[px.x], v[px.x]);
        return;
    }
    // the picture: 2.4 meters high, the beads and the springs between them
    float unit = resolution.y / 2.4;
    vec2 p = (gl_FragCoord.xy - vec2(0.5 * resolution.x, 0.55 * resolution.y)) / unit;
    float aa = 1.0 / unit;
    vec3 col = vec3(0.06, 0.065, 0.075) + 0.04 * (1.0 - smoothstep(0.0, 1.6, length(p)));
    vec2 a = past(0, 0).xy;
    float d = 1e9, b = 1e9;
    for (int i = 1; i < N; i++) {
        vec2 c = past(i, 0).xy;
        d = min(d, segment(p, a, c));
        b = min(b, length(p - c));
        a = c;
    }
    col = mix(col, vec3(0.95, 0.75, 0.45), line(d, 0.008, aa));
    col = mix(col, vec3(1.0, 0.9, 0.7), line(b, 0.016, aa));
    col = mix(col, vec3(0.8, 0.35, 0.3), disk(p, past(0, 0).xy, 0.04, aa));     // the hand
    fragColor = marked(vec4(col, 1.0));
}
