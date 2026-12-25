#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D spectrumTex;
out vec4 fragColor;

const float BARS = 64.0;
const float W = 0.0;                         // width of the average
const int TAPS = 16;

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}
float heard(float x) {                       // 0 is low, 1 is high
    return texture(spectrumTex, vec2(x, 0.5)).r;
}
float level(float x) {               // mean on [x - W/2, x + W/2]
    float sum = 0.0;
    for (int k = 0; k < TAPS; k++)
        sum += heard(x + W * ((float(k) + 0.5) / float(TAPS) - 0.5));
    return sum / float(TAPS);
}

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    float cell = floor(uv.x * BARS);         // which bar
    float x = uv.x * BARS - cell - 0.5;      // 0 in its middle
    float y = (uv.y - 0.25) / 0.68;          // 0 on the floor
    float h = level((cell + 0.5) / BARS) + 0.008;

    vec3 ink = palette(1.10 - 0.46 * uv.x);
    float bar = step(abs(x), 0.36) * step(abs(y), h);
    float light = y > 0.0 ? 0.4 + 0.6 * y / h : 0.22 * exp(4.0 * y);
    vec3 col = vec3(0.02, 0.02, 0.06) + 0.12 * ink * h;
    col = mix(col, ink * light, bar);
    fragColor = vec4(col, 1.0);
}
