#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ZOOM = 1.3;
const float FAR = 60.0;
const float HIGH = 3.0;                     // no tower is higher
float steps;

vec2 hash22(vec2 p) {
    highp uvec2 v = uvec2(ivec2(floor(p)));
    for (int i = 0; i < 3; i++) {
        v.x += v.y * 1664525u + 1013904223u;
        v.y += v.x * 1664525u;
        v ^= v >> 16u;
    }
    return vec2(v >> 8u) / 16777216.0;
}
float box3(vec3 p, vec3 b) {
    vec3 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0);
}
float map(vec3 p) {
    vec2 cell = floor(p.xz + 0.5), q = p.xz - cell;
    float h = 0.3 + (HIGH - 0.3) * pow(hash22(cell).x, 3.0);
    float tower = box3(vec3(q.x, p.y, q.y), vec3(0.35, h, 0.35));
    // the other towers are at least this far away
    float others = 0.65 - max(abs(q.x), abs(q.y));
    others = max(others, p.y - HIGH);
    return min(min(tower, others), p.y);
}
float march(vec3 ro, vec3 rd) {
    float t = 0.0;
    for (steps = 0.0; steps < 250.0; steps += 1.0) {
        float d = map(ro + t * rd);
        if (d < 0.001 || t > FAR) break;
        t += d;
    }
    return t;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 ro = vec3(0.5, 2.4, -time);
    vec3 forward = normalize(vec3(0.3 * sin(0.2 * time), -0.35, -1.0));
    vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(right, forward);
    vec3 rd = normalize(p.x * right + p.y * up + ZOOM * forward);

    float t = march(ro, rd);
    vec3 q = ro + t * rd;
    vec3 col = vec3(0.10, 0.13, 0.28);
    if (q.y > 0.01) {                       // windows: one cell each
        vec2 f = abs(q.xz - floor(q.xz + 0.5));
        vec2 w = 14.0 * vec2(f.x > f.y ? q.z : q.x, q.y);
        vec2 r = hash22(w + 100.0 * floor(q.xz + 0.5));
        vec2 g = abs(fract(w) - 0.5);
        if (r.x > 0.6 && max(g.x, g.y) < 0.3 && max(f.x, f.y) > 0.349)
            col = mix(vec3(1.0, 0.6, 0.2), vec3(1.0, 0.9, 0.7), r.y);
    }
    vec3 fog = mix(vec3(0.45, 0.20, 0.30), vec3(0.03, 0.04, 0.14),
                   smoothstep(-0.1, 0.5, rd.y));
    col = mix(fog, col, exp(-0.09 * t));
    fragColor = vec4(col, 1.0);
}
