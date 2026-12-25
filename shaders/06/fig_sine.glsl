#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float sineHash(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void main(void) {
    vec2 cell = floor(gl_FragCoord.xy / resolution.y * 180.0);
    // left: near the origin. right: 200000 cells away
    float far = step(0.5, gl_FragCoord.x / resolution.x);
    fragColor = vec4(vec3(sineHash(cell + 200000.0 * far)), 1.0);
}
