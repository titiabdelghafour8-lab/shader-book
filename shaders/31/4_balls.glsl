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

// Forty balls in a box that turns slowly. Each step: gravity changes the velocities, the velocities
// move the balls, then every pair that overlaps is pushed apart along the line between the centers,
// and the part of their velocities that brings them closer is reversed, times E (the restitution).
// As in 3_rope, each memory pixel (i, 0) = (x, y, vx, vy) replays all the balls and keeps ball i.
const int N = 40;
const float R = 0.06;            // the balls' radius, meters
const float E = 0.85;            // restitution: the speed kept in a bounce
const float BOX = 0.75;          // the box: -BOX to BOX
const int SUB = 4;

float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }

void main(void) {
    ivec2 px = ivec2(gl_FragCoord.xy);
    bool start = starting();
    float h = 1.0 / (60.0 * float(SUB));
    // the box turns like a drum: we stay in the box's frame, so gravity seems to turn the other way
    float ang = 0.5 * time;
    vec2 g = 9.8 * vec2(sin(ang), -cos(ang));
    if (px.y == 0 && px.x < N) {
        vec2 x[N], v[N];
        for (int i = 0; i < N; i++) {
            vec4 s = start ? vec4(-0.6 + 0.15 * float(i % 8) + 0.02 * hash(float(i)), -0.3 + 0.15 * float(i / 8), 2.0 * hash(float(i) + 3.0) - 1.0, 0.0) : past(i, 0);
            x[i] = s.xy; v[i] = s.zw;
        }
        for (int k = 0; k < SUB; k++) {
            for (int i = 0; i < N; i++) { v[i] += h * g; x[i] += h * v[i]; }
            for (int i = 0; i < N; i++) for (int j = i + 1; j < N; j++) {
                vec2 d = x[j] - x[i];
                float len = length(d);
                if (len < 2.0 * R && len > 1e-6) {
                    vec2 n = d / len;
                    float over = 2.0 * R - len;
                    x[i] -= 0.5 * over * n; x[j] += 0.5 * over * n;      // apart, half each
                    float vn = dot(v[j] - v[i], n);                   // closing speed, if negative
                    if (vn < 0.0) { vec2 j2 = 0.5 * (1.0 + E) * vn * n; v[i] += j2; v[j] -= j2; }
                }
            }
            for (int i = 0; i < N; i++) {                            // the walls
                for (int c = 0; c < 2; c++) {
                    if (x[i][c] < -BOX + R) { x[i][c] = -BOX + R; if (v[i][c] < 0.0) v[i][c] *= -E; }
                    if (x[i][c] > BOX - R) { x[i][c] = BOX - R; if (v[i][c] > 0.0) v[i][c] *= -E; }
                }
            }
        }
        fragColor = vec4(x[px.x], v[px.x]);
        return;
    }
    // the picture, turned with the box
    float unit = resolution.y / 2.3;
    vec2 q = (gl_FragCoord.xy - 0.5 * resolution) / unit;
    vec2 p = mat2(cos(ang), -sin(ang), sin(ang), cos(ang)) * q;    // into the box's frame
    float aa = 1.0 / unit;
    vec3 col = vec3(0.05, 0.055, 0.065);
    vec2 bp = abs(p);
    if (max(bp.x, bp.y) < BOX) col = vec3(0.1, 0.105, 0.12);
    col = mix(col, vec3(0.5), line(abs(max(bp.x, bp.y) - BOX - 0.01), 0.01, aa));
    for (int i = 0; i < N; i++) {
        vec4 s = past(i, 0);
        float speed = length(s.zw);
        vec3 ink = mix(vec3(0.25, 0.45, 0.9), vec3(1.0, 0.6, 0.25), clamp(speed / 2.5, 0.0, 1.0));   // blue slow, orange fast
        col = mix(col, ink, disk(p, s.xy, R - 0.004, aa));
    }
    fragColor = marked(vec4(col, 1.0));
}
