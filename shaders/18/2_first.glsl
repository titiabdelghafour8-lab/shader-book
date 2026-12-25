#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ZOOM = 1.5;          // bigger: narrower view
const float FAR = 40.0;          // beyond this, call it sky
float steps;                     // jumps made by the last march

float sphere(vec3 p, float r) {
    return length(p) - r;
}
float map(vec3 p) {
    float ball = sphere(p - vec3(0.0, 1.0, 0.0), 1.0);
    return min(ball, p.y);       // the ground is y = 0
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
    vec3 ro = vec3(0.0, 1.2, 4.5);
    vec3 right = vec3(1.0, 0.0, 0.0), up = vec3(0.0, 1.0, 0.0);
    vec3 forward = vec3(0.0, 0.0, -1.0);
    vec3 rd = normalize(p.x * right + p.y * up + ZOOM * forward);

    float t = march(ro, rd);
    vec3 col = vec3(1.0, 0.8, 0.5) * exp(-0.25 * (t - 3.0));
    fragColor = vec4(col, 1.0);
}
