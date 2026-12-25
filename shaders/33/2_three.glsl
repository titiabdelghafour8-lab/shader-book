#version 150
uniform float time;
uniform vec2 resolution;
uniform vec3 spectrum;                       // bass, mid, high
out vec4 fragColor;

const float GAIN = 1.0;

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y, R = 0.5;
    vec3 col = vec3(0.03, 0.03, 0.07);

    for (int i = 0; i < 3; i++) {
        float level = GAIN * spectrum[i];
        vec3 ink = palette(1.08 - 0.21 * float(i));
        float r = length(p - vec2(1.1 * float(i - 1), 0.0));
        float d = r - R * level;                          // the disc
        col += 0.4 * level * ink * exp(-5.0 * max(d, 0.0));
        col = mix(ink, col, smoothstep(-px, px, d));
        float one = abs(r - R) - 0.003;                   // level 1
        float mid = abs(r - 0.5 * R) - 0.001;             // level 0.5
        col = mix(vec3(0.6), col, smoothstep(-px, px, min(one, mid)));
    }
    fragColor = vec4(col, 1.0);
}
