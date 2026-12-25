#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// two random numbers in [0, 1) for each cell of side 1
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

// the same random heights, joined in two ways
void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    float x = 9.0 * uv.x, c = floor(x), f = x - c;
    bool top = uv.y > 0.5;
    float y = 2.0 * fract(2.0 * uv.y) - 0.5;      // from -0.5 to 1.5

    float s = top ? f : f * f * (3.0 - 2.0 * f);
    float ds = top ? 1.0 : 6.0 * f * (1.0 - f);
    float a = hash21(vec2(c, 3.0)), b = hash21(vec2(c + 1.0, 3.0));
    float h = mix(a, b, s);
    float slope = 2.25 * (b - a) * ds * resolution.y / resolution.x;

    float unit = 4.0 / resolution.y;              // one pixel, in y
    float d = abs(y - h) / sqrt(1.0 + slope * slope);
    vec3 col = vec3(1.0);
    float near = c + floor(f + 0.5);              // the nearest integer
    vec2 q = vec2((x - near) / 9.0 * resolution.x / resolution.y * 4.0,
                  y - hash21(vec2(near, 3.0)));
    float line = 1.0 - smoothstep(0.5 * unit, 1.5 * unit, abs(q.x));
    col = mix(col, vec3(0.87), line);
    col = mix(col, vec3(0.11, 0.27, 0.72), 1.0 - smoothstep(1.5 * unit, 2.5 * unit, d));
    col = mix(col, vec3(0.69, 0.28, 0.06), 1.0 - smoothstep(6.0 * unit, 7.0 * unit, length(q)));
    fragColor = vec4(col, 1.0);
}
