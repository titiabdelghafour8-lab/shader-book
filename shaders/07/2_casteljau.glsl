#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float segment(vec2 p, vec2 a, vec2 b) {
    vec2 u = b - a;
    float t = clamp(dot(p - a, u) / dot(u, u), 0.0, 1.0);
    return length(p - a - t * u);
}
// a quadratic Bezier curve: two mixes, then a mix of the mixes
vec2 bez(vec2 A, vec2 B, vec2 C, float t) {
    return mix(mix(A, B, t), mix(B, C, t), t);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    vec2 A = vec2(-1.2, -0.6);
    vec2 B = vec2(0.5 * sin(0.5 * time), 0.8);
    vec2 C = vec2(1.2, -0.5);
    float t = fract(0.25 * time);            // the pen, going from A to C every 4 seconds

    vec3 col = vec3(0.07, 0.08, 0.12);
    // the control polygon, thin and gray
    float dp = min(segment(p, A, B), segment(p, B, C));
    col = mix(col, vec3(0.35), 1.0 - smoothstep(0.0, px, dp - 0.5 * px));
    // the curve so far, as 48 small segments (the exact distance comes next)
    float dc = 1e9;
    for (int i = 0; i < 48; i++) {
        float t0 = t * float(i) / 48.0, t1 = t * float(i + 1) / 48.0;
        dc = min(dc, segment(p, bez(A, B, C, t0), bez(A, B, C, t1)));
    }
    col = mix(col, vec3(1.0, 0.72, 0.3), 1.0 - smoothstep(1.5 * px, 2.5 * px, dc));
    // the construction: P on AB, Q on BC, and the point on PQ
    vec2 P = mix(A, B, t), Q = mix(B, C, t), X = mix(P, Q, t);
    col = mix(col, vec3(0.4, 0.7, 1.0), 1.0 - smoothstep(0.0, px, segment(p, P, Q) - px));
    float dots = min(min(length(p - A), length(p - B)), length(p - C));
    col = mix(col, vec3(0.9), 1.0 - smoothstep(0.025 - px, 0.025 + px, dots));
    col = mix(col, vec3(0.4, 0.7, 1.0), 1.0 - smoothstep(0.02 - px, 0.02 + px, min(length(p - P), length(p - Q))));
    col = mix(col, vec3(1.0, 0.85, 0.5), 1.0 - smoothstep(0.03 - px, 0.03 + px, length(p - X)));
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
