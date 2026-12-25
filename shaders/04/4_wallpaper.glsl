#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float TURN = 1.5707963;                 // a quarter turn

mat2 rot(float a) {
    return mat2(cos(a), sin(a), -sin(a), cos(a));
}
float segment(vec2 p, vec2 a, vec2 b) {
    vec2 u = b - a;
    float t = clamp(dot(p - a, u) / dot(u, u), 0.0, 1.0);
    return length(p - a - t * u);
}
float letterF(vec2 p) {
    float d = segment(p, vec2(0.29, 0.05), vec2(0.29, 0.24));
    d = min(d, segment(p, vec2(0.29, 0.24), vec2(0.42, 0.24)));
    d = min(d, segment(p, vec2(0.29, 0.15), vec2(0.39, 0.15)));
    return d - 0.02;
}

void main(void) {
    vec2 p = 8.0 * gl_FragCoord.xy / resolution.x;
    float px = 8.0 / resolution.x;
    float panel = floor(0.5 * p.x);           // 0, 1, 2 or 3

    vec2 q = fract(p) - 0.5;                  // the cell
    float wall = 0.5 - max(abs(q.x), abs(q.y));

    if (panel == 1.0 || panel == 3.0) q = abs(q);
    if (panel == 2.0) q = rot(-TURN * floor(atan(q.y, q.x) / TURN)) * q;
    if (panel == 3.0 && q.y > q.x) q = q.yx;

    vec3 col = vec3(0.12, 0.15, 0.4) + 0.05 * mod(panel, 2.0);
    col *= 1.0 + 0.6 * (1.0 - smoothstep(px, 2.0 * px, wall));
    float d = letterF(q);
    col = mix(vec3(1.0, 0.8, 0.5), col, smoothstep(-px, px, d));
    fragColor = vec4(col, 1.0);
}
