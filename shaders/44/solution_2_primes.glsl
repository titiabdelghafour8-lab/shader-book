#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ZEROS[29] = float[29](
    14.135, 21.022, 25.011, 30.425, 32.935, 37.586, 40.919,
    43.327, 48.005, 49.774, 52.970, 56.446, 59.347, 60.832,
    65.113, 67.080, 69.546, 72.067, 75.705, 77.145, 79.337,
    82.910, 84.735, 87.425, 88.809, 92.492, 94.651, 95.871,
    98.831);

float signal(float x) {
    float sum = 0.0;
    for (int k = 0; k < 29; k++)
        sum -= cos(ZEROS[k] * log(x));
    return sum;
}

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    float px = 1.0 / resolution.y;
    float x = 1.5 + 18.5 * uv.x;
    float y = 26.0 * uv.y - 6.0;

    float h = signal(x);
    vec3 col = vec3(0.03, 0.03, 0.07);
    float whole = abs(x - floor(x + 0.5)) * resolution.x / 18.5;
    col += 0.13 * (1.0 - smoothstep(0.5, 1.5, whole));
    if (y > 0.0 && y < h) col += vec3(0.9, 0.5, 0.15) * y / 13.0;
    float slope = (signal(x + 0.001) - signal(x - 0.001)) / 0.002;
    slope *= 18.5 / 26.0 * resolution.y / resolution.x;
    float d = abs(y - h) / 26.0 / sqrt(1.0 + slope * slope);
    col = mix(vec3(1.0), col, smoothstep(px, 2.5 * px, d));
    fragColor = vec4(col, 1.0);
}
