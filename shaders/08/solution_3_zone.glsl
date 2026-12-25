#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float K = 3.14159265 / 400.0;

float sinc(float x) { return abs(x) < 1e-4 ? 1.0 : sin(x) / x; }

void main(void) {
    vec2 c = gl_FragCoord.xy - floor(vec2(0.3, 0.5) * resolution) - 0.5;
    float phase = K * dot(c, c);
    // the local frequency, in radians per pixel, along x and along y: 2 K c, exactly
    vec2 k = abs(2.0 * K * c);               // or abs(vec2(dFdx(phase), dFdy(phase)))
    float light = 0.5 + 0.5 * cos(phase) * sinc(0.5 * k.x) * sinc(0.5 * k.y);
    if (gl_FragCoord.x < 0.3 * resolution.x) light = 0.5 + 0.5 * cos(phase);   // left: as before
    fragColor = vec4(vec3(pow(light, 1.0 / 2.2)), 1.0);
}
