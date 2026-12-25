#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

vec2 hash22(vec2 p) {
    highp uvec2 v = uvec2(ivec2(floor(p)));
    for (int i = 0; i < 3; i++) {
        v.x += v.y * 1664525u + 1013904223u;
        v.y += v.x * 1664525u;
        v ^= v >> 16u;
    }
    return vec2(v >> 8u) / 16777216.0;   // 24 bits, over 2^24
}
float hash21(vec2 p) { return hash22(p).x; }

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    float x = fract(2.0 * uv.x);                  // two halves
    vec3 col = vec3(0.15 + 0.04 * x * uv.y);     // a very soft gradient
    if (uv.x > 0.5) col += (hash21(gl_FragCoord.xy) - 0.5) / 255.0;
    col = floor(255.0 * col + 0.5) / 255.0;      // what the screen does
    fragColor = vec4(20.0 * (col - 0.14), 1.0);   // contrast times 20
}
