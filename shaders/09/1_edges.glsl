#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ROWS = 22.0;                     // our pretend screen: 22 rows of big pixels

// > 0 when p is on the left of the edge from a to b
float edge(vec2 a, vec2 b, vec2 p) {
    vec2 e = b - a, d = p - a;
    return e.x * d.y - e.y * d.x;
}

void main(void) {
    float size = resolution.y / ROWS;        // one big pixel, in real pixels
    vec2 f = gl_FragCoord.xy / size;         // where we are, in big pixels
    vec2 center = floor(f) + 0.5;            // the center of our big pixel
    vec2 mid = 0.5 * resolution / size;

    // a triangle, counterclockwise, turning slowly
    vec2 tri[3];
    for (int i = 0; i < 3; i++) {
        float a = 0.15 * time + 2.0943951 * float(i);
        tri[i] = mid + 9.0 * vec2(cos(a), sin(a)) * vec2(1.4, 1.0);
    }
    vec3 e = vec3(edge(tri[0], tri[1], center), edge(tri[1], tri[2], center), edge(tri[2], tri[0], center));
    bool covered = e.x >= 0.0 && e.y >= 0.0 && e.z >= 0.0;

    // the three half-planes, faintly, and the covered big pixels
    vec3 ef = vec3(edge(tri[0], tri[1], f), edge(tri[1], tri[2], f), edge(tri[2], tri[0], f));
    vec3 col = vec3(0.06) + 0.05 * vec3(step(0.0, ef.x), step(0.0, ef.y), step(0.0, ef.z));
    if (covered) col = vec3(1.0, 0.65, 0.25);
    // the grid, the centers, and the true triangle
    vec2 g = abs(fract(f) - 0.5);
    col = mix(col, vec3(0.0), step(0.5 - 0.5 / size, max(g.x, g.y)));
    col = mix(col, vec3(0.8), 1.0 - smoothstep(0.06, 0.06 + 1.0 / size, length(f - center)));
    for (int i = 0; i < 3; i++) {
        vec2 a = tri[i], b = tri[(i + 1) % 3], u = b - a;
        float t = clamp(dot(f - a, u) / dot(u, u), 0.0, 1.0);
        col = mix(col, vec3(1.0), 1.0 - smoothstep(0.5 / size, 1.5 / size, length(f - a - t * u)));
    }
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
