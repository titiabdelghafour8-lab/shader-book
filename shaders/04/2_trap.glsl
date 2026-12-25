#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float SIZE = 0.8;
const int REACH = 0;        // 0: only my cell. 1: my neighbors too

float circle(vec2 p, float r) {
    return length(p) - r;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    vec2 cell = floor(p / SIZE + 0.5);

    float d = 1e9;
    for (int i = -REACH; i <= REACH; i++)
    for (int j = -REACH; j <= REACH; j++) {
        vec2 c = cell + vec2(i, j);           // a cell, maybe not mine
        float a = time + 2.0 * c.x + 3.0 * c.y;
        vec2 center = SIZE * c + 0.24 * vec2(cos(a), sin(a));
        d = min(d, circle(p - center, 0.2));
    }

    vec3 col = d < 0.0 ? vec3(1.0, 0.8, 0.5) : vec3(0.12, 0.15, 0.4);
    float line = abs(fract(10.0 * d + 0.5) - 0.5) / 10.0;
    col *= 0.45 + 0.55 * smoothstep(px, 2.5 * px, line);
    fragColor = vec4(col, 1.0);
}
