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

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 col = vec3(0.02, 0.025, 0.07) - vec3(0.01, 0.015, 0.03) * p.y;

    for (float k = 0.0; k < 4.0; k += 1.0) {      // four layers
        vec2 q = (3.0 + 2.0 * k) * p + 50.0 * k;
        vec2 c = floor(q), f = q - c;
        vec2 star = 0.2 + 0.6 * hash22(c);        // off the walls
        vec2 rnd = hash22(c + 1000.0);            // fresh numbers
        float size = 0.02 + 0.18 * pow(rnd.x, 6.0);    // few are big
        float glow = max(1.0 - length(f - star) / size, 0.0);
        float phase = 3.0 * time + 6.2831853 * rnd.y;
        vec3 tint = mix(
            vec3(1.0, 0.8, 0.6), vec3(0.6, 0.8, 1.0), rnd.y);
        col += tint * (0.75 + 0.25 * sin(phase))
                    * (glow * glow + pow(glow, 8.0));
    }
    fragColor = vec4(col, 1.0);
}
