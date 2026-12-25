#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

void main(void) {
    vec2 p = 2.0 * gl_FragCoord.xy / resolution - 1.0;
    float mask = step(length(p), 0.6);
    fragColor = vec4(mix(vec3(0.05, 0.06, 0.15), vec3(1.00, 0.93, 0.75), mask), 1.0);
}
