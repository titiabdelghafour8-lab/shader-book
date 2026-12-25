#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float rings(vec2 p) {
    return 0.5 + 0.5 * sin(90.0 * length(p));
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec2 shift = 0.15 * vec2(cos(0.5 * time), sin(0.5 * time));
    float x = rings(p + shift) * rings(p - shift);
    fragColor = vec4(vec3(x), 1.0);
}
