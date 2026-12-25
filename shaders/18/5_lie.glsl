#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ZOOM = 1.8;
const float FAR = 40.0;
const float L = 1.0;                        // 1.0: trust the map
float steps;

float sphere(vec3 p, float r) {
    return length(p) - r;
}
float map(vec3 p) {
    vec3 w = sin(8.0 * p);
    float bumps = 0.15 * w.x * w.y * w.z;
    float shell = abs(sphere(p, 1.0) + bumps) - 0.02;
    float cut = dot(p, vec3(0.8, 0.6, 0.0)) - 0.3;
    return max(shell, cut) / L;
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
    vec3 target = vec3(0.0);
    vec3 ro = 3.0 * vec3(sin(0.3 * time), 0.3, cos(0.3 * time));
    vec3 forward = normalize(target - ro);
    vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(right, forward);
    vec3 rd = normalize(p.x * right + p.y * up + ZOOM * forward);

    float t = march(ro, rd);
    vec3 col = vec3(1.0, 0.75, 0.45) * exp(-0.8 * (t - 1.8));
    if (t > FAR) col = vec3(0.05, 0.06, 0.14);
    fragColor = vec4(col, 1.0);
}
