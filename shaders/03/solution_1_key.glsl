#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float segment(vec2 p, vec2 a, vec2 b) {
    vec2 u = b - a;
    float t = clamp(dot(p - a, u) / dot(u, u), 0.0, 1.0);
    return length(p - a - t * u);
}
float box(vec2 p, vec2 b) {
    vec2 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;

    float ring = abs(length(p - vec2(-0.75, 0.1)) - 0.32) - 0.09;
    float shaft = segment(p, vec2(-0.4, 0.1), vec2(1.0, 0.1)) - 0.08;
    float bit = box(p - vec2(0.72, -0.1), vec2(0.16, 0.2)) - 0.02;
    float bite = length(p - vec2(0.72, -0.3)) - 0.09;
    float d = max(min(min(ring, shaft), bit), -bite);

    float glow = exp(-7.0 * max(d, 0.0));
    vec3 col = vec3(0.04, 0.10, 0.12) + vec3(0.5, 0.3, 0.1) * glow;
    vec3 gold = mix(vec3(1.0, 0.85, 0.45), vec3(0.75, 0.45, 0.12),
                    smoothstep(-0.05, 0.0, d));
    col = mix(gold, col, smoothstep(-px, px, d));
    fragColor = vec4(col, 1.0);
}
