#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float N = 6.0;        // how many slices
const int TIMES = 1;        // how many times we fold

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}
mat2 rot(float a) {
    return mat2(cos(a), sin(a), -sin(a), cos(a));
}
vec2 fold(vec2 p, float n) {
    float w = 6.2831853 / n;                  // the angle of one slice
    float a = mod(atan(p.y, p.x) + 0.5 * w, w) - 0.5 * w;
    return length(p) * vec2(cos(a), abs(sin(a)));
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    vec3 col = vec3(0.03, 0.02, 0.08);

    for (int i = 0; i < TIMES; i++) {
        p = fold(p, N);
        p = 1.5 * rot(0.4 + 0.15 * time) * (p - vec2(0.55, 0.16));
        px *= 1.5;                            // we zoomed in: so did px
        float hue = 0.23 * float(i) + 0.05 * time;
        float ring = abs(length(p) - 0.35) - 0.05;
        float disc = length(p - vec2(0.1, 0.1)) - 0.12;
        col = mix(palette(hue + 0.1), col, smoothstep(-px, px, ring));
        col = mix(palette(hue + 0.6), col, smoothstep(-px, px, disc));
    }
    fragColor = vec4(col, 1.0);
}
