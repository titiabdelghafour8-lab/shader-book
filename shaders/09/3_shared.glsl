#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ROWS = 16.0;

float edge(vec2 a, vec2 b, vec2 p) {
    vec2 e = b - a, d = p - a;
    return e.x * d.y - e.y * d.x;
}
// the top-left rule, for a counterclockwise triangle with y going up:
// a left edge goes down, a top edge is horizontal and goes left
bool owns(vec2 a, vec2 b) {
    vec2 e = b - a;
    return e.y < 0.0 || (e.y == 0.0 && e.x < 0.0);
}
bool inside(vec2 a, vec2 b, vec2 c, vec2 p, bool rule) {
    vec3 e = vec3(edge(a, b, p), edge(b, c, p), edge(c, a, p));
    if (!rule) return e.x >= 0.0 && e.y >= 0.0 && e.z >= 0.0;
    return (e.x > 0.0 || (e.x == 0.0 && owns(a, b)))
        && (e.y > 0.0 || (e.y == 0.0 && owns(b, c)))
        && (e.z > 0.0 || (e.z == 0.0 && owns(c, a)));
}

void main(void) {
    float size = resolution.y / ROWS;
    vec2 f = gl_FragCoord.xy / size;
    bool rule = f.x > 0.5 * resolution.x / size;           // right half: with the rule
    vec2 o = rule ? vec2(floor(0.5 * resolution.x / size) + 2.0, 2.0) : vec2(1.0, 2.0);   // whole numbers
    vec2 center = floor(f) + 0.5;
    // two triangles sharing the edge from (3.5, 1.5) to (9.5, 11.5): it goes through pixel centers
    vec2 A = o + vec2(0.5, 4.5), B = o + vec2(3.5, 0.5), C = o + vec2(9.5, 10.5), D = o + vec2(12.0, 6.0);
    int count = 0;
    if (inside(A, B, C, center, rule)) count++;
    if (inside(B, D, C, center, rule)) count++;
    vec3 col = count == 0 ? vec3(0.06) : count == 1 ? vec3(1.0, 0.65, 0.25) : vec3(1.0, 0.1, 0.1);
    vec2 g = abs(fract(f) - 0.5);
    col = mix(col, vec3(0.0), step(0.5 - 0.5 / size, max(g.x, g.y)));
    col = mix(col, vec3(0.8), 1.0 - smoothstep(0.06, 0.06 + 1.0 / size, length(f - center)));
    vec2 v[4] = vec2[4](A, B, C, D);
    for (int i = 0; i < 5; i++) {            // the five edges: AB, BC, CA, BD, DC
        vec2 a = i < 3 ? v[i] : (i == 3 ? B : D), b = i < 3 ? v[(i + 1) % 3] : (i == 3 ? D : C);
        vec2 u = b - a;
        float t = clamp(dot(f - a, u) / dot(u, u), 0.0, 1.0);
        col = mix(col, vec3(1.0), 1.0 - smoothstep(0.5 / size, 1.5 / size, length(f - a - t * u)));
    }
    if (abs(f.x - 0.5 * resolution.x / size) < 1.0 / size) col = vec3(0.4, 0.7, 1.0);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
