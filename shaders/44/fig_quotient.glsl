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
vec2 cexp(vec2 z) { return exp(z.x) * vec2(cos(z.y), sin(z.y)); }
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

// n^(-s) = exp(-s ln n)
vec2 npow(float n, vec2 s) { return cexp(-log(n) * s); }

const float TERMS = 200.0;

vec2 eta(vec2 s) {
    vec2 sum = vec2(0.0);
    float sign = 1.0;
    for (float n = 1.0; n <= TERMS; n += 1.0) {
        sum += sign * npow(n, s);
        sign = -sign;
    }
    return sum + 0.5 * sign * npow(TERMS + 1.0, s);
}

vec2 f(vec2 s) {
    return cdiv(eta(s), vec2(1.0, 0.0) - 2.0 * npow(2.0, s));
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec2 s = vec2(0.5 - 3.0 * p.y, 12.0 + 3.0 * p.x);
    vec3 col = domainColor(f(s));
    if (s.x < 0.0) col *= 0.25;
    col = mix(col, vec3(1.0), step(abs(s.x - 1.0), 0.008));
    fragColor = vec4(col, 1.0);
}
