#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float edge(vec2 a, vec2 b, vec2 p) {
    vec2 e = b - a, d = p - a;
    return e.x * d.y - e.y * d.x;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec2 A = vec2(-1.2, -0.8), B = vec2(1.3, -0.6), C = vec2(0.2 * sin(0.5 * time), 0.9);
    float area = edge(A, B, C);              // twice the area of ABC
    // each weight: the area of the small triangle facing that corner, over the whole
    vec3 l = vec3(edge(B, C, p), edge(C, A, p), edge(A, B, p)) / area;
    vec3 col = vec3(0.05);
    if (min(l.x, min(l.y, l.z)) >= 0.0) {
        col = l.x * vec3(1.0, 0.1, 0.1) + l.y * vec3(0.1, 1.0, 0.1) + l.z * vec3(0.1, 0.2, 1.0);
        vec3 lines = abs(fract(10.0 * l + 0.5) - 0.5) / fwidth(10.0 * l);   // lines where a weight is k/10
        col *= 0.6 + 0.4 * smoothstep(0.5, 1.5, min(lines.x, min(lines.y, lines.z)));
    }
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
