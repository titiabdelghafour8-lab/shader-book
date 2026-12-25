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

// Warm-up: three planets, all with the swapped lines, launched sideways from distance 1 at speeds
// 1.2, 1.414 (the square root of 2) and 1.6. Each has its own sun: three panels.
// The planets live in pixels (0, 0), (1, 0) and (2, 0), as (x, y, vx, vy).
const float SPEED[3] = float[3](1.2, 1.41421356, 1.6);
const float H = 0.025;          // the time step: 1.5 time units per second, at 60 frames per second
const float KEEP = 0.996;       // how much of the trail stays, each frame

vec2 accel(vec2 x) { float r = length(x); return -x / (r * r * r); }   // the sun's pull, G M = 1

vec4 advance(vec4 s, bool swapped) {
    vec2 x = s.xy, v = s.zw;
    if (!swapped) {
        vec2 a = accel(x);
        x = x + H * v;          // position, with the old velocity
        v = v + H * a;          // velocity, with the old position's pull
    } else {
        v = v + H * accel(x);   // velocity first
        x = x + H * v;          // then position, with the new velocity
    }
    return vec4(x, v);
}

void main(void) {
    ivec2 px = ivec2(gl_FragCoord.xy);
    bool start = starting();
    if (px.y == 0 && px.x < 3) {                       // the three planets
        vec4 s = start ? vec4(1.0, 0.0, 0.0, SPEED[px.x]) : past(px.x, 0);
        fragColor = advance(s, true);
        return;
    }
    // the picture: three panels, 12 units high, the sun at a third of the height
    float w = resolution.x / 3.0;
    int k = min(int(gl_FragCoord.x / w), 2);
    bool right = true;
    float unit = resolution.y / 12.0;
    vec2 p = (gl_FragCoord.xy - vec2((float(k) + 0.5) * w, 0.3 * resolution.y)) / unit;
    float aa = 1.0 / unit;
    vec3 col = start ? vec3(0.0) : past(px.x, px.y).rgb * KEEP;       // the old picture, fading
    vec4 s = past(k, 0);
    vec3 ink = k == 0 ? vec3(0.35, 0.8, 1.0) : k == 1 ? vec3(0.6, 1.0, 0.5) : vec3(1.0, 0.55, 0.25);
    col = max(col, ink * 0.8 * line(segment(p, s.xy - H * s.zw, s.xy), 1.5 * aa, aa));   // the trail
    col = max(col, vec3(0.12) * line(abs(length(p) - 1.0), 0.6 * aa, aa));                // the true circle
    col = max(col, vec3(1.0, 0.85, 0.4) * disk(p, vec2(0.0), 0.12, aa));                   // the sun
    vec3 shown = max(col, ink * disk(p, s.xy, 0.06, aa));                                 // the planet, now
    if (abs(gl_FragCoord.x - w) < 1.0 || abs(gl_FragCoord.x - 2.0 * w) < 1.0) shown = vec3(0.4);
    fragColor = marked(vec4(shown, 1.0));
}
