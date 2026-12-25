#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float K = 3.14159265 / 400.0;          // in pixels: the phase is K r^2

void main(void) {
    vec2 c = gl_FragCoord.xy - floor(vec2(0.3, 0.5) * resolution) - 0.5;   // in pixels: c is a pair of integers
    float r2 = dot(c, c);
    float light = 0.5 + 0.5 * cos(K * r2);   // one sample per pixel, at its center
    fragColor = vec4(vec3(pow(light, 1.0 / 2.2)), 1.0);
}
