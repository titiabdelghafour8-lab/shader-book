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

// l = log w:  l.x = ln|w|,  l.y = arg w
vec3 logColor(vec2 l) {
    l.x = clamp(l.x, -60.0, 60.0);
    vec3 hue = 0.55 + 0.45 * cos(l.y + vec3(0.0, -2.0944, 2.0944));
    float ring = 0.75 + 0.25 * fract(l.x / log(2.0));
    float zero = 1.0 / (1.0 + 0.25 * exp(-0.5 * l.x));
    float pole = 1.0 / (1.0 + 9.0 * exp(-0.5 * l.x));
    return mix(hue * ring * zero, vec3(1.0), pole);
}
vec3 domainColor(vec2 w) {
    return logColor(clog(w + vec2(1e-15, 0.0)));
}

const float STEPS = 30.0;

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec2 z = 1.5 * p;
    float n;
    for (n = 0.0; n < STEPS; n += 1.0) {
        vec2 z2 = cmul(z, z);
        vec2 P = cmul(z2, z) - vec2(1.0, 0.0);
        if (length(P) < 0.001) break;
        z -= cdiv(P, 3.0 * z2);
    }
    vec3 col = domainColor(z) * exp(-0.09 * n);
    fragColor = vec4(1.3 * col, 1.0);
}
