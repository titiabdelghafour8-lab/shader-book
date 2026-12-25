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

vec2 inverseSquare(vec2 z) {
    return cdiv(vec2(1.0, 0.0), cmul(z, z));
}

vec2 weierstrass(vec2 z) {
    z -= floor(z + 0.5);
    vec2 sum = inverseSquare(z);
    for (float a = -6.0; a <= 6.0; a += 1.0)
        for (float b = -6.0; b <= 6.0; b += 1.0) {
            vec2 w = vec2(a, b);
            if (dot(w, w) > 0.5)
                sum += inverseSquare(z - w) - inverseSquare(w);
        }
    return sum;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    fragColor = vec4(domainColor(weierstrass(1.3 * p)), 1.0);
}
