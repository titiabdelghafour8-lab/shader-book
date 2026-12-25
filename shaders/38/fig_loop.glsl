#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

vec2 clog(vec2 z) { return vec2(log(length(z)), atan(z.y, z.x)); }

// l = log w:  l.x = ln|w|,  l.y = arg w
vec3 logColor(vec2 l) {
    l.x = clamp(l.x, -60.0, 60.0);
    vec3 hue = 0.55 + 0.45 * cos(l.y + vec3(0.0, -2.0944, 2.0944));
    float ring = 0.75 + 0.25 * fract(l.x / log(2.0));
    float zero = 1.0 / (1.0 + 0.25 * exp(-0.5 * l.x));
    float pole = 1.0 / (1.0 + 9.0 * exp(-0.5 * l.x));
    return mix(hue * ring * zero, vec3(1.0), pole);
}

vec2 logF(vec2 z) {
    vec2 l = 2.0 * clog(z - vec2(-1.0, 0.0));
    l += clog(z - vec2(0.2, 0.6));
    l -= clog(z - vec2(0.2, -0.6));
    l -= 3.0 * clog(z - vec2(1.2, 0.1));
    return l;
}

const vec2 CENTER = vec2(-0.45, 0.25);
const float RADIUS = 0.85;

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec2 z = 1.2 * p;
    vec3 col = logColor(logF(z));
    float d = abs(length(z - CENTER) - RADIUS);
    float px = 2.4 / resolution.y;
    float band = 1.0 - smoothstep(0.05, 0.05 + 2.0 * px, d);
    vec2 pure = vec2(0.7, logF(z).y);
    vec3 dim = mix(vec3(0.05, 0.06, 0.10), col, 0.28);
    fragColor = vec4(mix(dim, logColor(pure), band), 1.0);
}
