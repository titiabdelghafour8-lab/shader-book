#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float STEPS = 300.0;

vec2 cmul(vec2 a, vec2 b) {
    return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x);
}

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec2 z = 1.3 * p;                         // the pixel is the start
    vec2 c = vec2(-0.8, 0.156);               // the same for everybody

    float n;
    for (n = 0.0; n < STEPS; n += 1.0) {
        if (length(z) > 2.0) break;           // it will never come back
        z = cmul(z, z) + c;
    }

    vec3 col = palette(0.03 * n + 0.5);
    if (n == STEPS) col = vec3(0.0);          // still here at the end
    fragColor = vec4(col, 1.0);
}
