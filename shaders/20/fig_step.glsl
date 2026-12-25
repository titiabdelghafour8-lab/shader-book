#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float L = 1.2;        // the ground is never steeper than this

float ground(float x) {     // slopes: 0.55 + 0.35 + 0.28 < 1.2
    return 0.50 * sin(1.1 * x + 0.9) + 0.14 * sin(2.5 * x + 4.6)
         + 0.04 * sin(7.0 * x) - 0.45;
}
float segment(vec2 p, vec2 a, vec2 b) {
    vec2 u = b - a;
    return length(p - a - clamp(dot(p - a, u) / dot(u, u), 0.0, 1.0) * u);
}
void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    p = 1.35 * p + vec2(0.0, 0.25);
    float px = 2.7 / resolution.y;
    vec2 eye = vec2(0.9 * sin(0.3 * time + 0.35), 0.62);
    vec2 foot = vec2(eye.x, ground(eye.x));
    float gap = eye.y - foot.y, safe = gap / sqrt(1.0 + L * L);

    vec3 col = vec3(0.96, 0.97, 0.99);
    // where the ground is allowed to be: under the cone
    float cone = foot.y + L * abs(p.x - eye.x) - p.y;
    col = mix(col, vec3(0.80, 0.86, 0.96), step(0.0, cone));
    col = mix(col, vec3(0.20, 0.27, 0.36), step(p.y, ground(p.x)));
    float r = length(p - eye);
    vec3 rust = vec3(0.80, 0.33, 0.08), blue = vec3(0.11, 0.27, 0.72);
    col = mix(rust, col, smoothstep(0.0, 2.0 * px, abs(r - gap) - px));
    col = mix(col, blue, 0.18 * step(r, safe));
    col = mix(blue, col, smoothstep(0.0, 2.0 * px, abs(r - safe) - px));
    float line = segment(p, eye, foot) - px;
    col = mix(vec3(0.1), col, smoothstep(0.0, 2.0 * px, line));
    col = mix(vec3(0.1), col, smoothstep(0.0, 2.0 * px, r - 0.022));
    fragColor = vec4(col, 1.0);
}
