#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float M = 8.0;
const float N = 8.0;

vec2 cmul(vec2 a, vec2 b) {
    return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x);
}
vec2 cdiv(vec2 a, vec2 b) {
    return cmul(a, vec2(b.x, -b.y)) / dot(b, b);
}
vec2 clog(vec2 z) { return vec2(log(length(z)), atan(z.y, z.x)); }

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}

const vec2 A = vec2(0.6, 0.0);              // the two centers: A and -A

void main(void) {
    vec2 z = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec2 v = clog(cdiv(z - A, z + A));
    vec2 k = vec2(N, -M) / 6.2831853;
    vec2 w = cmul(v, k);
    w.x -= 0.5 * time;

    // one pixel, seen from w: its size times |k| |v'(z)|
    float s = 2.0 / resolution.y * length(k);
    s *= length(2.0 * A) / (length(z - A) * length(z + A));

    vec2 q = clamp(sin(3.1415927 * w) / (3.1415927 * s), -1.0, 1.0);
    float board = 0.5 + 0.5 * q.x * q.y;
    vec3 col = palette(0.05 - 0.08 * v.x);
    fragColor = vec4(mix(vec3(0.04, 0.04, 0.12), col, board), 1.0);
}
