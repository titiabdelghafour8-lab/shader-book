#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float circle(vec2 p, float r) {
    return length(p) - r;
}
float segment(vec2 p, vec2 a, vec2 b) {
    vec2 u = b - a;
    float t = clamp(dot(p - a, u) / dot(u, u), 0.0, 1.0);
    return length(p - a - t * u);
}
float box(vec2 p, vec2 b) {       // b = half width, half height
    vec2 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;

    float d = box(p, vec2(0.7, 0.4));

    vec3 col = d < 0.0 ? vec3(1.0, 0.8, 0.5) : vec3(0.12, 0.15, 0.4);
    // one line every 0.1
    float line = abs(fract(10.0 * d + 0.5) - 0.5) / 10.0;
    col *= 0.45 + 0.55 * smoothstep(px, 2.5 * px, line);
    col = mix(vec3(1.0), col, smoothstep(2.0 * px, 4.0 * px, abs(d)));
    fragColor = vec4(col, 1.0);
}
