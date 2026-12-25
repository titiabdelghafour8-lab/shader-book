#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float FPS = 24.0;
const float N = 3.0;                         // blades
// one third of a turn per frame, plus a little: the fan seems to creep forward slowly
const float OMEGA = 6.2831853 / N * FPS * 1.01;

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    float film = floor(time * FPS) / FPS;
    vec2 q = p;
    float a = atan(q.y, q.x) - OMEGA * film;
    float r = length(q);
    // a blade: a petal shape in the angle, between radius 0.15 and 0.85
    float blade = cos(N * a) - 0.6 + 0.4 * r;
    float m = smoothstep(-px, px, blade / (N * max(r, 0.1))) * step(0.15, r) * (1.0 - smoothstep(0.85 - px, 0.85 + px, r));
    m = max(m, 1.0 - smoothstep(0.15 - px, 0.15 + px, r));
    vec3 col = mix(vec3(0.07, 0.08, 0.12), vec3(0.85, 0.9, 1.0), m);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
