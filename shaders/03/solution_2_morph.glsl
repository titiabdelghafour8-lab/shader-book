#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float box(vec2 p, vec2 b) {
    vec2 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;

    float a = box(p, vec2(0.9, 0.15));
    float b = abs(length(p) - 0.6) - 0.08;
    float d = mix(a, b, 0.5 + 0.5 * sin(time));

    vec3 col = d < 0.0 ? vec3(1.0, 0.8, 0.5) : vec3(0.12, 0.15, 0.4);
    float line = abs(fract(10.0 * d + 0.5) - 0.5) / 10.0;
    col *= 0.45 + 0.55 * smoothstep(px, 2.5 * px, line);
    col = mix(vec3(1.0), col, smoothstep(2.0 * px, 4.0 * px, abs(d)));
    fragColor = vec4(col, 1.0);
}
