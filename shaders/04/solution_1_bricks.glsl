#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const vec2 SIZE = vec2(0.5, 0.2);

float box(vec2 p, vec2 b) {
    vec2 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;

    float row = floor(p.y / SIZE.y + 0.5);
    p.x += 0.5 * SIZE.x * mod(row, 2.0);      // every other row slides
    vec2 cell = floor(p / SIZE + 0.5);
    vec2 q = p - SIZE * cell;

    float d = box(q, 0.5 * SIZE - 0.03) - 0.015;
    float light = 0.75 + 0.25 * sin(1.3 * cell.x + 0.9 * cell.y - time);
    vec3 brick = vec3(0.75, 0.32, 0.20) * light;
    brick *= 0.7 + 0.3 * smoothstep(0.0, 0.03, -d);     // rounded edge
    vec3 mortar = vec3(0.80, 0.76, 0.70);
    vec3 col = mix(brick, mortar, smoothstep(-px, px, d));
    fragColor = vec4(col, 1.0);
}
