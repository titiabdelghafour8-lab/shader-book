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

const float STEPS = 170.0;
const float FAR = 34.0;

// x = Re s, z = Im s, and the height is -log|zeta|
float height(vec2 s) {
    float h = -clog(zeta(s)).x;
    if (h < 0.0) return -2.2 * (1.0 - exp(h / 2.2));
    return -log(exp(-h) + 0.08);
}

float march(vec3 ro, vec3 rd) {
    float t = max(0.0, (2.6 - ro.y) / min(rd.y, -0.001)), before = t;
    for (float i = 0.0; i < STEPS && t < FAR; i += 1.0) {
        vec3 q = ro + t * rd;
        float gap = q.y - height(q.xz);
        if (gap < 0.0) break;
        before = t;
        // the slope grows like 1/|zeta|: small steps up high
        float slow = min(1.0, exp(gap - q.y));
        t += clamp(0.35 * slow * (1.0 - exp(-gap)), 0.012, 0.35);
    }
    if (t >= FAR) return FAR;
    for (float i = 0.0; i < 6.0; i += 1.0) {
        float m = 0.5 * (before + t);
        vec3 q = ro + m * rd;
        if (q.y < height(q.xz)) t = m; else before = m;
    }
    return t;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float go = mod(1.2 * time, 80.0) - 7.0;
    vec3 ro = vec3(1.3 + 2.6 * sin(0.2 * time + 0.9), 3.9, go);
    vec3 forward = normalize(vec3(0.6, 0.2, go + 9.0) - ro);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), forward));
    vec3 up = cross(forward, right);
    vec3 rd = normalize(p.x * right + p.y * up + 2.3 * forward);

    float high = max(0.0, rd.y + 0.35);
    vec3 sky = mix(vec3(0.42, 0.20, 0.30), vec3(0.02, 0.03, 0.10),
                   1.0 - exp(-7.0 * high));
    float t = march(ro, rd);
    vec3 col = sky;
    if (t < FAR) {
        vec3 q = ro + t * rd;
        float e = 0.01 + 0.002 * t, h = height(q.xz);
        vec3 n = normalize(vec3(h - height(q.xz + vec2(e, 0.0)), e,
                                h - height(q.xz + vec2(0.0, e))));
        vec3 sun = normalize(vec3(0.75, 0.55, 0.35));

        // chapter 38's hues, mixed into dark rock
        float a = clog(zeta(q.xz)).y;
        vec3 hue = 0.55 + 0.45 * cos(a + vec3(0.0, -2.0944, 2.0944));
        vec3 rock = mix(vec3(0.10, 0.13, 0.24), hue, 0.5);
        col = rock * (vec3(0.16, 0.19, 0.34)
                      + vec3(1.55, 1.25, 0.95) * max(0.0, dot(n, sun)));

        // one contour line each time |zeta| doubles
        float ring = abs(fract(h / log(2.0) + 0.5) - 0.5) * log(2.0);
        float steep = sqrt(1.0 - n.y * n.y) / n.y + 0.001;
        float w = 0.010 + 0.0018 * t;
        col *= 0.5 + 0.5 * smoothstep(0.4 * w, w, ring / steep);

        // the critical line, and the light at the top of the towers
        float road = 0.018 + 0.0012 * t;
        col += vec3(1.0, 0.75, 0.35)
             * (1.0 - smoothstep(0.5 * road, road, abs(q.x - 0.5)));
        col += vec3(1.0, 0.55, 0.20) * smoothstep(1.0, 2.5, h);
        // haze far away, and where 32-bit floats give up (Re s < -4.8)
        float haze = 1.0 - smoothstep(-4.8, -3.0, q.x);
        col = mix(col, sky, max(haze, smoothstep(12.0, FAR, t)));
    }
    fragColor = vec4(pow(col, vec3(0.8)), 1.0);
}
