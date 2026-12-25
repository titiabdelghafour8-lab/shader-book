#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float N = 5.0;        // how many waves
const float ZOOM = 45.0;

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;

    float sum = 0.0;
    for (float k = 0.0; k < N; k += 1.0) {
        float a = 6.2831853 * k / N;
        vec2 dir = vec2(cos(a), sin(a));      // the N-th roots of unity
        sum += cos(ZOOM * dot(p, dir) + time);
    }
    float x = sum / N;                        // between -1 and 1

    fragColor = vec4(palette(0.55 * x + 0.4), 1.0);
}
