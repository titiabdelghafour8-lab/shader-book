#version 150
uniform float time;
uniform vec2 resolution;
uniform vec3 spectrum;                       // bass, mid, high
uniform sampler2D spectrumTex;
out vec4 fragColor;

const float N = 8.0;

mat2 rot(float a) {
    return mat2(cos(a), sin(a), -sin(a), cos(a));
}
vec2 fold(vec2 p, float n) {
    float w = 6.2831853 / n;
    float a = mod(atan(p.y, p.x) + 0.5 * w, w) - 0.5 * w;
    return length(p) * vec2(cos(a), abs(sin(a)));
}
float segment(vec2 p, vec2 a, vec2 b) {
    vec2 u = b - a, v = p - a;
    return length(v - u * clamp(dot(v, u) / dot(u, u), 0.0, 1.0));
}
float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0);
    return min(a, b) - h * h / (4.0 * k);
}
float heard(float x) {
    return texture(spectrumTex, vec2(x, 0.5)).r;
}

float flower(vec2 p, float bass, float mid) {
    float d = abs(length(p) - 0.13 - 0.09 * bass) - 0.01;   // the drum
    for (int i = 0; i < 3; i++) {                           // 3 crowns
        float k = float(i);
        vec2 q = fold(rot((0.10 - 0.07 * k) * time + 0.39 * k) * p, N);
        q.x -= 0.32 + 0.24 * k + 0.06 * bass * (k + 1.0);
        q = rot(0.5 + 1.2 * mid + 0.4 * sin(0.3 * time + k)) * q;
        float petal = segment(q, vec2(-0.09, 0.0), vec2(0.09, 0.0));
        petal = abs(petal - 0.045 - 0.05 * mid) - 0.004;    // outline
        d = smin(d, petal, 0.10);
    }
    return d;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    float bass = spectrum.x, mid = spectrum.y, high = spectrum.z;
    p *= 1.12 - 0.08 * bass;                                // the kick
    float r = length(p), d = flower(p, bass, mid);

    vec3 ink = mix(vec3(1.00, 0.55, 0.15), vec3(0.95, 0.18, 0.45),
                   smoothstep(0.15, 0.55, r));
    ink = mix(ink, vec3(0.20, 0.40, 1.00), smoothstep(0.5, 0.95, r));

    // level lines run outward, and each direction hears its own note
    float line = abs(fract(d / 0.05 - 0.4 * time) - 0.5) * 0.05;
    line = 1.0 - smoothstep(px, 2.5 * px, line);
    float ear = heard(abs(atan(p.x, -p.y)) / 3.1415927);
    float shine = 0.20 * exp(-r) + 0.5 * ear * exp(-1.5 * d)
                + 0.7 * high * smoothstep(0.3, 1.4, r);

    vec3 col = vec3(0.02, 0.01, 0.05) + ink * line * shine;
    col += ink * (0.22 + 0.25 * bass) * exp(-8.0 * abs(d));
    col += (ink + 0.25) * 0.005 / (abs(d) + 0.004);         // neon
    fragColor = vec4(col, 1.0);
}
