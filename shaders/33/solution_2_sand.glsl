#version 150
uniform float time;
uniform vec2 resolution;
uniform vec3 spectrum;
out vec4 fragColor;

float hash21(vec2 p) {                       // chapter 6
    highp uvec2 v = uvec2(ivec2(floor(p)));
    for (int i = 0; i < 3; i++) {
        v.x += v.y * 1664525u + 1013904223u;
        v.y += v.x * 1664525u;
        v ^= v >> 16u;
    }
    return float(v.x >> 8u) / 16777216.0;
}
// a standing wave of the square plate [0, pi]^2, free at the edges
float mode(vec2 z, float n, float m) {
    return cos(n * z.x) * cos(m * z.y) - cos(m * z.x) * cos(n * z.y);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec2 z = 3.1415927 * (0.5 + 0.5 * p / 0.92);
    float u = (0.25 + spectrum.x) * mode(z, 1.0, 4.0)
            + 1.2 * spectrum.y * mode(z, 3.0, 5.0)
            + 1.5 * spectrum.z * mode(z, 7.0, 10.0);

    // sand stays where the plate is still
    float size = max(1.0, resolution.y / 600.0);
    float grain = hash21(gl_FragCoord.xy / size);
    float sand = exp(-14.0 * abs(u)) + 0.02;
    vec3 col = vec3(0.10, 0.11, 0.14) + 0.05 * u;
    col = mix(col, vec3(0.96, 0.84, 0.62), step(grain, sand));
    if (max(abs(p.x), abs(p.y)) > 0.92) col = vec3(0.02);
    fragColor = vec4(col, 1.0);
}
