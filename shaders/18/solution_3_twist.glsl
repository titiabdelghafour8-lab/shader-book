#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ZOOM = 1.8;
const float FAR = 40.0;
const float K = 3.0;                        // radians per meter
const float R = 1.0;                        // the tower fits in it
float steps;

mat2 rot(float a) {
    return mat2(cos(a), sin(a), -sin(a), cos(a));
}
float box3(vec3 p, vec3 b) {
    vec3 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0);
}
float tower(vec3 p) {                       // four legs, floors
    vec3 q = vec3(abs(p.x) - 0.5, p.y, abs(p.z) - 0.5);
    float legs = box3(q, vec3(0.12, 3.0, 0.12));
    p.y -= clamp(floor(p.y / 0.5 + 0.5), -6.0, 6.0) * 0.5;
    return min(legs, box3(p, vec3(0.62, 0.05, 0.62)));
}
float map(vec3 p) {
    float far = length(p.xz) - R;
    if (far > 0.1) return far;              // go to the cylinder first
    float s = K * (R + 0.1);
    float L = 0.5 * (s + sqrt(s * s + 4.0));
    p.xz = rot(K * p.y + 0.5 * time) * p.xz;
    return tower(p) / L;
}
float march(vec3 ro, vec3 rd) {
    float t = 0.0;
    for (steps = 0.0; steps < 300.0; steps += 1.0) {
        float d = map(ro + t * rd);
        if (d < 0.001 || t > FAR) break;
        t += d;
    }
    return t;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 ro = vec3(-1.3, 1.0, 4.2);
    vec3 forward = normalize(vec3(0.7, 0.3, 0.0) - ro);
    vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(right, forward);
    vec3 rd = normalize(p.x * right + p.y * up + ZOOM * forward);

    float t = march(ro, rd);
    vec3 sky = vec3(0.05, 0.06, 0.14);
    vec3 col = vec3(1.0, 0.75, 0.45) * exp(-0.45 * (t - 3.0));
    if (t > FAR) col = sky;
    col += vec3(0.25, 0.45, 0.9) * 0.004 * steps;
    fragColor = vec4(col, 1.0);
}
