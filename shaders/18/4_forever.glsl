#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ZOOM = 1.2;
const float FAR = 60.0;
const float SIZE = 4.0;                     // one planet per cube
float steps;

float sphere(vec3 p, float r) {
    return length(p) - r;
}
float torus(vec3 p, float R, float r) {
    return length(vec2(length(p.xz) - R, p.y)) - r;
}
vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}
float map(vec3 p) {
    vec3 q = p - SIZE * floor(p / SIZE + 0.5);
    return min(sphere(q, 0.5), torus(q, 1.0, 0.1));
}
float march(vec3 ro, vec3 rd) {
    float t = 0.0;
    for (steps = 0.0; steps < 150.0; steps += 1.0) {
        float d = map(ro + t * rd);
        if (d < 0.001 || t > FAR) break;
        t += d;
    }
    return t;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 ro = vec3(2.0, 2.0 + sin(0.3 * time), -2.0 * time);
    vec2 look = vec2(sin(0.2 * time), 0.4 * sin(0.13 * time));
    vec3 forward = normalize(vec3(look, -1.0));
    vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(right, forward);
    vec3 rd = normalize(p.x * right + p.y * up + ZOOM * forward);

    float t = march(ro, rd);
    vec3 fog = vec3(0.62, 0.50, 0.72);
    vec3 col = 1.3 * palette(0.95 + 0.02 * t) * exp(-0.04 * steps);
    col = mix(fog, col, exp(-0.06 * t));
    fragColor = vec4(col, 1.0);
}
