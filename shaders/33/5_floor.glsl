#version 150
uniform float time;
uniform vec2 resolution;
uniform vec3 spectrum;
out vec4 fragColor;

const float PUSH = 0.08;                     // how far the bass pushes
const float SIZE = 0.12;

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float r = length(p);
    float phase = 9.0 * r - 4.0 * time;
    float wave = sin(phase) * exp(-0.8 * r);
    p += PUSH * spectrum.x * wave * p / (r + 0.1);

    vec2 q = p - SIZE * floor(p / SIZE + 0.5);
    float px = 2.0 / resolution.y;
    float disc = length(q) - 0.026 - 0.02 * spectrum.x * wave;
    vec3 ink = palette(0.85 + 0.3 * wave * (0.3 + spectrum.x));
    vec3 night = vec3(0.02, 0.03, 0.08);
    vec3 col = mix(ink, night, smoothstep(-px, px, disc));
    fragColor = vec4(col, 1.0);
}
