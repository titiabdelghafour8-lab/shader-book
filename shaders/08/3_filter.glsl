#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float A = 3.14159265 / 1200.0;         // the phase is A x^2, x in pixels

float sinc(float x) { return abs(x) < 1e-4 ? 1.0 : sin(x) / x; }

void main(void) {
    vec2 f = gl_FragCoord.xy;
    float band = floor(3.0 * f.y / resolution.y);       // 2: top, 1: middle, 0: bottom
    float light;
    if (band == 2.0) {                       // one sample at the center
        light = 0.5 + 0.5 * cos(A * f.x * f.x);
    } else if (band == 1.0) {                // 16 samples inside the pixel
        light = 0.0;
        for (int i = 0; i < 4; i++)
        for (int j = 0; j < 4; j++) {
            float x = f.x + (float(i) - 1.5) / 4.0;
            light += 0.5 + 0.5 * cos(A * x * x);
        }
        light /= 16.0;
    } else {                                 // the mean over the pixel, from the local frequency
        float phase = A * f.x * f.x;
        float k = abs(dFdx(phase));          // how much the phase turns over one pixel
        light = 0.5 + 0.5 * cos(phase) * sinc(0.5 * k);
    }
    if (abs(fract(3.0 * f.y / resolution.y + 0.5) - 0.5) * resolution.y / 3.0 < 1.5) light = 0.0;
    fragColor = vec4(vec3(pow(light, 1.0 / 2.2)), 1.0);
}
