#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ZOOM = 1.4;

vec2 fold(vec2 p, float n) {
    float w = 6.2831853 / n;
    float a = mod(atan(p.y, p.x) + 0.5 * w, w) - 0.5 * w;
    return length(p) * vec2(cos(a), abs(sin(a)));
}
vec2 grid(vec2 p, vec2 size) {
    return p - size * floor(p / size + 0.5);
}

void main(void) {
    vec2 p = ZOOM * (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 * ZOOM / resolution.y;

    // two rectangular grids: keep the closer center
    vec2 size = vec2(1.0, sqrt(3.0));
    vec2 q = grid(p, size), other = grid(p + 0.5 * size, size);
    if (dot(other, other) < dot(q, q)) q = other;
    float side = sin(6.0 * atan(q.y, q.x));
    q = fold(q, 6.0);

    // a strap through the middle of the edge at 60 degrees, and mirrors
    float d[3];
    d[0] = 0.5 * q.x - 0.8660254 * q.y - 0.25;
    d[1] = 0.5 * q.x + 0.8660254 * q.y - 0.25;
    d[2] = q.x - 0.25;

    vec3 col = vec3(0.16, 0.09, 0.06), cane = vec3(0.90, 0.68, 0.38);
    for (int k = 0; k < 3; k++) {
        float e = abs(d[side > 0.0 ? k : 2 - k]) - 0.07;
        col *= 1.0 - 0.6 * exp(-max(e, 0.0) / 0.015);
        float shade = 0.8 + 0.2 * cos(45.0 * (e + 0.07));
        col = mix(shade * cane, col, smoothstep(-px, px, e));
    }
    fragColor = vec4(col, 1.0);
}
