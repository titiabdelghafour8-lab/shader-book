#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float M = 13.0;       // arms one way
const float N = 21.0;       // arms the other way

vec2 cmul(vec2 a, vec2 b) {
    return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x);
}
vec2 clog(vec2 z) { return vec2(log(length(z)), atan(z.y, z.x)); }

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}

void main(void) {
    vec2 z = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec2 k = vec2(N, -M) / 6.2831853;
    vec2 w = cmul(clog(z), k);
    w.x -= 0.5 * time;

    // one pixel, seen from w: its size times |k| |log'(z)|
    float s = 2.0 / resolution.y * length(k) / length(z);

    // a chessboard in the plane of w, with soft edges
    vec2 q = clamp(sin(3.1415927 * w) / (3.1415927 * s), -1.0, 1.0);
    float board = 0.5 + 0.5 * q.x * q.y;
    vec3 col = palette(0.12 - 0.15 * log(length(z)));
    fragColor = vec4(mix(vec3(0.04, 0.04, 0.12), col, board), 1.0);
}
