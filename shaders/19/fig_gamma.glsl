#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float line = step(0.5, fract(gl_FragCoord.y / 16.0));  // half white
    float gray = p.x < 0.0 ? 0.5 : pow(0.5, 1.0 / 2.2);
    vec2 q = abs(vec2(abs(p.x) - 0.85, p.y)) - 0.35;
    float c = max(q.x, q.y) < 0.0 ? gray : line;
    fragColor = vec4(vec3(c), 1.0);
}
