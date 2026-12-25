#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float segment(vec2 p, vec2 a, vec2 b) {      // chapter 3
    vec2 u = b - a;
    float t = clamp(dot(p - a, u) / dot(u, u), 0.0, 1.0);
    return length(p - a - t * u);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;

    // a star drawn with one pen: ten corners, five out and five in
    float d = 1e9;
    vec2 prev;
    for (int i = 0; i <= 10; i++) {
        float a = 0.2 * time + 6.2831853 * float(i) / 10.0 + 1.5707963;
        float r = (i % 2 == 0) ? 0.8 : 0.32;
        vec2 q = r * vec2(cos(a), sin(a));
        if (i > 0) d = min(d, segment(p, prev, q));
        prev = q;
    }

    // the distance itself, as rings every 0.1, and the stroke: all points within W
    const float W = 0.04;
    vec3 col = vec3(0.07, 0.08, 0.12) + 0.06 * smoothstep(0.4, 0.5, abs(fract(10.0 * d) - 0.5));
    col = mix(col, vec3(1.0, 0.72, 0.3), 1.0 - smoothstep(W - px, W + px, d));
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
