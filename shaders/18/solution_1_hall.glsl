#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ZOOM = 1.2;
const float FAR = 60.0;
const float SIZE = 4.0;                     // from column to column
float steps;

float torus(vec3 p, float R, float r) {
    return length(vec2(length(p.xz) - R, p.y)) - r;
}
float map(vec3 p) {
    vec2 q = p.xz - SIZE * floor(p.xz / SIZE + 0.5);
    float d = min(p.y, length(q) - 0.25);   // floor, columns
    d = min(d, torus(vec3(q.x, p.y - 0.1, q.y), 0.28, 0.1));
    d = min(d, torus(vec3(q.x, p.y - 2.4, q.y), 0.27, 0.07));
    // solid above y = 2.5, minus round tunnels in two directions
    vec2 a = 0.5 * SIZE - abs(q);           // distance to their axes
    float h = p.y - 2.5;
    float roof = max(-h, 1.7 - length(vec2(a.x, h)));
    return min(d, max(roof, 1.7 - length(vec2(a.y, h))));
}
float march(vec3 ro, vec3 rd) {
    float t = 0.0;
    for (steps = 0.0; steps < 200.0; steps += 1.0) {
        float d = map(ro + t * rd);
        if (d < 0.001 || t > FAR) break;
        t += d;
    }
    return t;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 ro = vec3(2.0, 1.4, -time);
    float a = 0.35 + 0.3 * sin(0.2 * time);
    vec3 forward = vec3(sin(a), 0.05, -cos(a));
    vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(right, forward);
    vec3 rd = normalize(p.x * right + p.y * up + ZOOM * forward);

    float t = march(ro, rd);
    vec3 col = vec3(0.55, 0.28, 0.20) * 1.9 * exp(-0.03 * steps);
    col = mix(vec3(1.0, 0.80, 0.50), col, exp(-0.003 * t * t));
    fragColor = vec4(col, 1.0);
}
