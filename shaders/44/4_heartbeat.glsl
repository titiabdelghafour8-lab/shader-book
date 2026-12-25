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

// Stirling's formula for the angle that makes zeta real on the line
float theta(float t) {
    return 0.5 * t * log(t / 6.2831853) - 0.5 * t - 0.3926991
         + 1.0 / (48.0 * t);
}

float Z(float t) {
    return cmul(cexp(vec2(0.0, theta(t))), zeta(vec2(0.5, t))).x;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    float t = 20.0 + 7.0 * p.x + mod(1.5 * time, 80.0);
    float y = 5.0 * p.y;

    float h = Z(t);
    float slope = (Z(t + 0.01) - Z(t - 0.01)) / 0.02;
    float d = abs(y - h) / sqrt(1.0 + slope * slope * 0.51) / 5.0;

    vec3 side = h > 0.0 ? vec3(1.0, 0.55, 0.2) : vec3(0.2, 0.6, 1.0);
    vec3 col = vec3(0.03, 0.03, 0.07);
    if (y * h > 0.0 && abs(y) < abs(h))
        col += side * (0.1 + 0.35 * abs(y / h));
    col += side * 0.3 * exp(-30.0 * d);
    col += 0.3 * (1.0 - smoothstep(px, 2.0 * px, abs(p.y)));
    col = mix(vec3(1.0), col, smoothstep(2.0 * px, 4.0 * px, d));

    float zero = length(vec2(h / (abs(slope) + 0.001), y) / 5.0);
    col += vec3(1.0, 0.85, 0.5) * exp(-900.0 * zero * zero);
    fragColor = vec4(col, 1.0);
}
