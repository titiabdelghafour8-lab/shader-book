#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ZOOM = 1.8;
const float FAR = 40.0;
float steps;

float sphere(vec3 p, float r) {
    return length(p) - r;
}
float box3(vec3 p, vec3 b) {
    vec3 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0);
}
float torus(vec3 p, float R, float r) {     // lies flat, axis y
    return length(vec2(length(p.xz) - R, p.y)) - r;
}
float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0);
    return min(a, b) - h * h / (4.0 * k);
}

float things(vec3 p) {
    vec3 a = p - vec3(-2.6, 0.9, 0.0);      // a ring that eats a ball
    float up = 1.1 * sin(time);
    float d = smin(torus(a.xzy, 0.7, 0.2),
                   sphere(a - vec3(0.0, up, 0.0), 0.35), 0.4);
    vec3 b = p - vec3(0.0, 0.8, 0.0);       // a cube minus a ball
    float cube = box3(b, vec3(0.7)) - 0.1;
    d = min(d, max(cube, -sphere(b, 0.98)));
    d = min(d, sphere(b, 0.4));
    vec3 c = p - vec3(2.6, 0.7, 0.0);       // two rings, linked
    d = min(d, torus(c - vec3(0.35, 0.0, 0.0), 0.6, 0.12));
    return min(d, torus((c + vec3(0.35, 0.0, 0.0)).xzy, 0.6, 0.12));
}
float map(vec3 p) {
    return min(p.y, things(p));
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
    vec3 target = vec3(0.0, 0.7, 0.0);
    float a = 0.4 * sin(0.3 * time);
    vec3 ro = vec3(6.0 * sin(a), 3.0, 6.0 * cos(a));
    vec3 forward = normalize(target - ro);
    vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(right, forward);
    vec3 rd = normalize(p.x * right + p.y * up + ZOOM * forward);

    float t = march(ro, rd);
    vec3 q = ro + t * rd;                   // where the ray stopped
    vec3 col = vec3(1.0, 0.8, 0.5) * exp(-0.03 * steps);
    float d = things(q);
    if (q.y < d) {                          // the ground: draw lines
        float line = abs(fract(5.0 * d + 0.5) - 0.5) / 5.0;
        col = mix(vec3(0.12, 0.15, 0.4), vec3(0.3, 0.45, 0.8), exp(-d));
        col *= 0.5 + 0.5 * smoothstep(0.002 * t, 0.004 * t, line);
    }
    col = mix(vec3(0.05, 0.06, 0.14), col, exp(-0.0006 * t * t * t));
    if (t > FAR) col = vec3(0.05, 0.06, 0.14);
    fragColor = vec4(col, 1.0);
}
