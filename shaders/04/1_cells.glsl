#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float SIZE = 0.4;                       // width of a cell

float circle(vec2 p, float r) {
    return length(p) - r;
}
vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.33, 0.67)));
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;

    vec2 cell = floor(p / SIZE + 0.5);        // cell number
    vec2 q = p - SIZE * cell;                 // position in the cell

    float far = length(cell);
    float r = 0.11 + 0.06 * sin(far - 2.0 * time);
    float d = circle(q, r);

    vec3 col = vec3(0.05, 0.06, 0.15);
    col = mix(palette(0.08 * far + 0.1), col, smoothstep(-px, px, d));
    fragColor = vec4(col, 1.0);
}
