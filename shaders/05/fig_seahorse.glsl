#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const vec2 CENTER = vec2(-0.743643887, 0.131825904);
const float ZOOM = 5000.0;
const float STEPS = 2000.0;

vec2 cmul(vec2 a, vec2 b) {
    return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x);
}

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec2 c = CENTER + p / ZOOM;               // the pixel is c
    vec2 z = vec2(0.0);                       // everybody starts at 0

    float n;
    for (n = 0.0; n < STEPS; n += 1.0) {
        if (length(z) > 100.0) break;
        z = cmul(z, z) + c;
    }

    float x = n - log2(log(length(z)));       // the smooth count
    vec3 col = palette(0.03 * x + 0.5);
    if (n == STEPS) col = vec3(0.0);
    fragColor = vec4(col, 1.0);
}
