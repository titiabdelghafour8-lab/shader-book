#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float STEPS = 400.0;

vec2 cmul(vec2 a, vec2 b) {
    return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x);
}
vec2 cexp(vec2 z) { return exp(z.x) * vec2(cos(z.y), sin(z.y)); }

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}

vec3 julia(vec2 z, vec2 c) {
    float n, low = 1e9;
    for (n = 0.0; n < STEPS; n += 1.0) {
        if (length(z) > 100.0) break;
        z = cmul(z, z) + c;
        if (n < 16.0) low = min(low, length(z));
    }
    if (n == STEPS) return palette(0.4 + 0.5 * low);   // never left
    float x = n - log2(log(length(z)));
    return palette(0.5 - 0.22 * log(1.15 + 0.15 * max(x, 0.0)));
}

void main(void) {
    // walk along the coast of the Mandelbrot set, 2% too far out
    float a = 3.1416 + 2.6 * sin(0.04 * time);
    vec2 u = 0.5 * cexp(vec2(0.0, a));
    vec2 c = 1.02 * (u - cmul(u, u));

    vec3 col = vec3(0.0);
    for (float k = 0.0; k < 4.0; k += 1.0) {  // 4 samples per pixel
        vec2 q = gl_FragCoord.xy;
        q += 0.5 * vec2(mod(k, 2.0), floor(k / 2.0)) - 0.25;
        q = (2.0 * q - resolution) / resolution.y;
        col += 0.25 * julia(1.25 * q, c);
    }
    fragColor = vec4(col, 1.0);
}
