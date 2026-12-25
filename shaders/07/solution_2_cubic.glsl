#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

vec2 cubic(vec2 A, vec2 B, vec2 C, vec2 D, float t) {      // de Casteljau, one level more
    vec2 ab = mix(A, B, t), bc = mix(B, C, t), cd = mix(C, D, t);
    return mix(mix(ab, bc, t), mix(bc, cd, t), t);
}
vec2 cubicSpeed(vec2 A, vec2 B, vec2 C, vec2 D, float t) { // the derivative
    return 3.0 * mix(mix(B - A, C - B, t), mix(C - B, D - C, t), t);
}
vec2 cubicAccel(vec2 A, vec2 B, vec2 C, vec2 D, float t) {
    return 6.0 * mix(C - 2.0 * B + A, D - 2.0 * C + B, t);
}

float distCubic(vec2 p, vec2 A, vec2 B, vec2 C, vec2 D) {
    // 1. sample: the best of 16 points is near the true answer
    float best = 0.0, dmin = 1e9;
    for (int i = 0; i <= 16; i++) {
        float t = float(i) / 16.0;
        vec2 q = cubic(A, B, C, D, t) - p;
        if (dot(q, q) < dmin) { dmin = dot(q, q); best = t; }
    }
    // 2. Newton on g(t) = (X(t) - p) . X'(t), whose zeros are the nearest points
    float t = best;
    for (int i = 0; i < 4; i++) {
        vec2 q = cubic(A, B, C, D, t) - p;
        vec2 v = cubicSpeed(A, B, C, D, t);
        float g = dot(q, v);
        float dg = dot(v, v) + dot(q, cubicAccel(A, B, C, D, t));
        if (abs(dg) > 1e-9) t = clamp(t - g / dg, 0.0, 1.0);
    }
    return min(sqrt(dmin), length(cubic(A, B, C, D, t) - p));
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    vec2 A = vec2(-1.2, -0.4), D = vec2(1.2, 0.4);
    vec2 B = vec2(-0.2 + 0.6 * sin(0.5 * time), 1.3), C = vec2(0.2, -1.3);
    float d = distCubic(p, A, B, C, D);
    vec3 col = mix(vec3(0.95, 0.6, 0.25), vec3(0.15, 0.3, 0.6), smoothstep(0.0, 1.2, d));
    col *= 0.75 + 0.25 * smoothstep(0.3, 0.5, abs(fract(10.0 * d) - 0.5));
    col = mix(col, vec3(1.0), 1.0 - smoothstep(px, 2.0 * px, d));
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
