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

float vnoise(vec2 p) {
    vec2 c = floor(p), f = p - c;         // which cell, where in it
    vec2 s = f * f * (3.0 - 2.0 * f);     // the weights
    float bl = hash21(c);                 // bottom left corner
    float br = hash21(c + vec2(1.0, 0.0));
    float tl = hash21(c + vec2(0.0, 1.0));
    float tr = hash21(c + vec2(1.0, 1.0));
    return mix(mix(bl, br, s.x), mix(tl, tr, s.x), s.y);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    fragColor = vec4(vec3(vnoise(4.0 * p)), 1.0);
}
