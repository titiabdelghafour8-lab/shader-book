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

vec2 zeta(vec2 s) {
    float N = 8.0 + floor(0.6 * abs(s.y));
    vec2 sum = vec2(0.0);
    for (float n = 1.0; n < N; n += 1.0) sum += npow(n, s);

    vec2 u = npow(N, s);
    sum += cdiv(N * u, s - vec2(1.0, 0.0)) + 0.5 * u;

    vec2 k = cmul(s, u) / N;
    sum += k / 12.0;
    k = cmul(cmul(k, s + vec2(1.0, 0.0)), s + vec2(2.0, 0.0)) / (N*N);
    sum -= k / 720.0;
    k = cmul(cmul(k, s + vec2(3.0, 0.0)), s + vec2(4.0, 0.0)) / (N*N);
    sum += k / 30240.0;
    k = cmul(cmul(k, s + vec2(5.0, 0.0)), s + vec2(6.0, 0.0)) / (N*N);
    sum -= k / 1209600.0;
    return sum;
}

const float ZOOM = 3.0;

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec2 s = vec2(0.5 - ZOOM * p.y, ZOOM * p.x + mod(time, 90.0));
    vec3 col = domainColor(zeta(s) - vec2(1.0, 0.0));
    if (s.x < 0.0 || s.x > 1.0) col *= 0.5;
    col = mix(col, vec3(1.0), 0.6 * step(abs(s.x - 0.5), 0.003 * ZOOM));
    fragColor = vec4(col, 1.0);
}
