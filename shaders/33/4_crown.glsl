#version 150
uniform float time;
uniform vec2 resolution;
uniform vec3 spectrum;
uniform sampler2D spectrumTex;
out vec4 fragColor;

const float BARS = 120.0;                    // around the whole circle
const float R = 0.45;

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}
float heard(float x) {
    return texture(spectrumTex, vec2(x, 0.5)).r;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    float r = length(p);
    float turn = atan(p.x, -p.y) / 6.2831853;      // 0 at the bottom

    float cell = floor(turn * BARS) + 0.5;
    float x = abs(2.0 * cell / BARS);              // 0 to 1, both ways
    float h = 0.02 + 0.45 * heard(x);
    // distance to the middle line of the bar, then round its ends
    float a = 6.2831853 * (turn - cell / BARS);
    vec2 q = r * vec2(sin(a), cos(a)) - vec2(0.0, R);
    q.y -= clamp(q.y, 0.0, h);
    float d = length(q) - 0.007;

    vec3 ink = palette(1.10 - 0.46 * x);
    vec3 col = vec3(0.02, 0.02, 0.06);
    float tip = 0.45 * heard(abs(2.0 * turn));     // no cells here
    float halo = abs(r - R - 0.5 * tip) - 0.5 * tip;
    col += 0.3 * ink * exp(-16.0 * max(halo, 0.0));
    col = mix(ink, col, smoothstep(-px, px, d));
    float drum = r - 0.30 - 0.10 * spectrum.x;
    float glow = 0.004 + 0.01 * spectrum.x;
    col += palette(1.08) * glow / (abs(drum) + 0.006);
    fragColor = vec4(col, 1.0);
}
