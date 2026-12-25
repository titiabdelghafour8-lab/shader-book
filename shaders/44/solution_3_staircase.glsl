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

// how much the argument of zeta turns from 2 + it to 1/2 + it
float turnTo(float t) {
    float sum = 0.0;
    vec2 before = zeta(vec2(2.0, t));
    sum += clog(before).y;
    for (float i = 1.0; i <= 24.0; i += 1.0) {
        vec2 now = zeta(vec2(2.0 - 1.5 * i / 24.0, t));
        sum += clog(cdiv(now, before)).y;
        before = now;
    }
    return sum;
}

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    float px = 1.0 / resolution.y;
    float t = 6.0 + 60.0 * uv.x;
    float smoothPart = theta(t) / 3.14159265 + 1.0;
    float count = smoothPart + turnTo(t) / 3.14159265;

    vec3 col = vec3(0.03, 0.03, 0.07);
    float y = 16.0 * uv.y - 1.0;
    if (y > 0.0 && y < count) col = vec3(0.14, 0.25, 0.48);
    if (abs(fract(y + 0.5) - 0.5) < 8.0 * px) col += 0.06;
    float d = abs(y - smoothPart) / 16.0;
    col = mix(vec3(1.0, 0.65, 0.25), col, smoothstep(px, 3.0 * px, d));
    fragColor = vec4(col, 1.0);
}
