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

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec2 z = 6.0 * p;
    float n = floor(exp2(mod(0.6 * time, 9.0)));
    vec2 l = n * clog(vec2(1.0, 0.0) + z / n);
    fragColor = vec4(logColor(l), 1.0);
}
