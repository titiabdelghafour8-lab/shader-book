#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;
out vec4 fragColor;

const float N = 14.0;                        // colors on the wheel
const float SIZE = 3.0;                      // pixels per cell

float hash21(vec2 p) {
    highp uvec2 v = uvec2(ivec2(floor(p)));
    for (int i = 0; i < 3; i++) {
        v.x += v.y * 1664525u + 1013904223u;
        v.y += v.x * 1664525u;
        v ^= v >> 16u;
    }
    return float(v.x >> 8u) / 16777216.0;
}
float before(vec2 d) {                 // a whole number, 0 to N - 1
    vec2 n = floor(resolution / SIZE);
    vec2 cell = mod(floor(gl_FragCoord.xy / SIZE) + d, n);
    vec2 uv = (cell + 0.5) * SIZE / resolution;
    return floor(texture(prevFrame, uv).r * N + 0.5);
}

void main(void) {
    float k = before(vec2(0.0));
    float next = mod(k + 1.0, N);            // the color after k
    if (before(vec2(1.0, 0.0)) == next
     || before(vec2(-1.0, 0.0)) == next
     || before(vec2(0.0, 1.0)) == next
     || before(vec2(0.0, -1.0)) == next)
        k = next;
    if (time < 0.1)
        k = floor(N * hash21(floor(gl_FragCoord.xy / SIZE)));
    float a = 6.2831853 * k / N;     // red remembers, the rest is free
    fragColor = vec4(k / N, 0.45 - 0.35 * cos(a),
                     0.5 + 0.4 * sin(a), 1.0);
}
