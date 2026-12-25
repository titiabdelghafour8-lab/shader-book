#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// The box [1 1 1 1 1]/5, convolved with itself n times, n = 1 to 8: bars. The bell curve of the same
// variance, n (5*5 - 1)/12 = 2n: the line. Each second, one more blur.
const int MAXN = 8, W = 5, R = 2, SIZE = 2 * R * MAXN + 1;

void main(void) {
    int n = 1 + int(mod(time, 8.0));
    float a[SIZE], b[SIZE];
    for (int k = 0; k < SIZE; k++) a[k] = 0.0;
    a[R * MAXN] = 1.0;                               // a single 1 in the middle: the picture of one bright pixel
    for (int m = 0; m < n; m++) {                    // blur it n times
        for (int k = 0; k < SIZE; k++) {
            float sum = 0.0;
            for (int i = -R; i <= R; i++) {
                int j = k + i;
                if (j >= 0 && j < SIZE) sum += a[j];
            }
            b[k] = sum / float(W);
        }
        for (int k = 0; k < SIZE; k++) a[k] = b[k];
    }
    // x axis: positions -20 .. 20; y axis: 0 .. 0.45
    vec2 uv = gl_FragCoord.xy / resolution;
    float x = mix(-21.0, 21.0, uv.x), y = uv.y * 0.5 - 0.03;
    int k = int(floor(x + 0.5)) + R * MAXN;
    float bar = (k >= 0 && k < SIZE && abs(x - round(x)) < 0.38 && y > 0.0 && y < a[k]) ? 1.0 : 0.0;
    float var = float(n) * float(W * W - 1) / 12.0;
    float bell = exp(-x * x / (2.0 * var)) / sqrt(2.0 * 3.14159265 * var);
    float px = 0.5 / resolution.y;                   // one pixel, in units of y
    float line = smoothstep(2.5 * px, 1.0 * px, abs(y - bell) / sqrt(1.0 + pow(-x / var * bell * 42.0 / 0.5 * resolution.y / resolution.x, 2.0)));
    vec3 col = mix(vec3(0.97, 0.96, 0.93), vec3(0.25, 0.45, 0.75), bar);
    col = mix(col, vec3(0.6), smoothstep(px * 1.5, 0.0, abs(y)));
    col = mix(col, vec3(0.85, 0.2, 0.15), line);
    fragColor = vec4(col, 1.0);
}
