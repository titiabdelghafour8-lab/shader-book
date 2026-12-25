#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

void main(void) {
    // the center is (0,0), y goes from -1 to 1
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;            // the size of one pixel

    float d = length(p);                      // distance to the center
    float mask = 1.0 - smoothstep(0.6 - px, 0.6 + px, d);

    vec3 night = vec3(0.05, 0.06, 0.15);
    vec3 moon  = vec3(1.00, 0.93, 0.75);
    fragColor = vec4(mix(night, moon, mask), 1.0);
}
