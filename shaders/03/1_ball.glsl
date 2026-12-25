#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float N = 1.0;        // which norm

float pnorm(vec2 p, float n) {
    p = abs(p);
    return pow(pow(p.x, n) + pow(p.y, n), 1.0 / n);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;

    float d = pnorm(p, N) - 0.7;              // negative inside
    float mask = 1.0 - smoothstep(-px, px, d);

    vec3 night = vec3(0.05, 0.06, 0.15);
    vec3 moon  = vec3(1.00, 0.93, 0.75);
    fragColor = vec4(mix(night, moon, mask), 1.0);
}
