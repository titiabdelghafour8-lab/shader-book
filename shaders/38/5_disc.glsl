#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

vec2 cmul(vec2 a, vec2 b) {
    return vec2(a.x*b.x - a.y*b.y, a.x*b.y + a.y*b.x);
}
vec2 cdiv(vec2 a, vec2 b) {
    return cmul(a, vec2(b.x, -b.y)) / dot(b, b);
}
vec2 clog(vec2 z) { return vec2(log(length(z)), atan(z.y, z.x)); }

const float ZEROS = 5.0;
const float TILES = 12.0;

// a zero at a, and a pole at its mirror image outside the disc
vec2 logFactor(vec2 z, vec2 a) {
    vec2 mirror = vec2(1.0 - a.x*z.x - a.y*z.y, a.y*z.x - a.x*z.y);
    return clog(z - a) - clog(mirror);
}

vec2 logF(vec2 z) {
    vec2 l = vec2(0.0);
    for (float k = 0.0; k < ZEROS; k += 1.0) {
        float a = 6.2831853 * k / ZEROS + 0.13 * time;
        float r = 0.55 + 0.3 * sin(0.31 * time + 2.4 * k);
        l += logFactor(z, r * vec2(cos(a), sin(a)));
    }
    vec2 e = vec2(cos(0.2 * time), -sin(0.2 * time));
    return l + 0.35 * cdiv(z + e, z - e);
}

vec3 tiles(vec2 l) {
    l.x = clamp(l.x, -60.0, 60.0);
    vec3 hue = 0.55 + 0.45 * cos(l.y + vec3(0.0, -2.0944, 2.0944));
    vec2 q = fract(l * TILES / 6.2831853);
    float relief = 0.45 + 0.3 * q.x + 0.25 * q.y;
    float zero = 1.0 / (1.0 + 0.25 * exp(-0.5 * l.x));
    float pole = 1.0 / (1.0 + 9.0 * exp(-0.5 * l.x));
    if (l.x > 0.0) relief *= 0.35;
    vec3 star = vec3(1.0, 0.95, 0.85);
    return mix(1.15 * hue * relief * zero, star, pole * pole);
}

void main(void) {
    vec3 col = vec3(0.0);
    for (float i = 0.0; i < 9.0; i += 1.0) {
        vec2 shift = vec2(mod(i, 3.0), floor(i / 3.0)) / 3.0 - 0.333;
        vec2 p = (2.0 * (gl_FragCoord.xy + shift) - resolution)
               / resolution.y;
        col += tiles(logF(1.25 * p)) / 9.0;
    }
    fragColor = vec4(col, 1.0);
}
