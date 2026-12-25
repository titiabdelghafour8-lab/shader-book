#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ZOOM = 4.0;
const float FAR = 40.0;
float steps;

float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0);
    return min(a, b) - h * h / (4.0 * k);
}
float sphere(vec3 p, float r) { return length(p) - r; }

// the segment of chapter 3, in 3D, with a radius
float stick(vec3 p, vec3 a, vec3 b, float r) {
    vec3 u = b - a;
    float t = clamp(dot(p - a, u) / dot(u, u), 0.0, 1.0);
    return length(p - a - t * u) - r;
}
float pear(vec3 p) {
    return smin(sphere(p - vec3(0.0, 0.46, 0.0), 0.46),
                sphere(p - vec3(0.05, 1.08, 0.0), 0.20), 0.55);
}
float stalk(vec3 p) {
    return stick(p, vec3(0.06, 1.25, 0.0), vec3(0.16, 1.5, 0.0), 0.022);
}
// half a circle and a small foot, turned around the vertical axis
float bowl(vec3 p) {
    vec2 q = vec2(length(p.xz), p.y - 0.74);
    float d = q.y < 0.0 ? abs(length(q) - 0.68)
                        : length(q - vec2(0.68, 0.0));
    float foot = length(vec2(q.x - 0.27, p.y - 0.045)) - 0.045;
    return smin(d - 0.035, foot, 0.08);
}
float plums(vec3 p) {
    float d =  sphere(p - vec3(-0.27, 0.63,  0.10), 0.29);
    d = min(d, sphere(p - vec3( 0.29, 0.64,  0.13), 0.29));
    d = min(d, sphere(p - vec3( 0.02, 0.66, -0.31), 0.29));
    return min(d, sphere(p - vec3(0.02, 1.02, 0.02), 0.27));
}
const vec3 PEAR = vec3(-1.05, 0.0, 0.0), BOWL = vec3(0.45, 0.0, -0.1);
const vec3 BALL = vec3(-0.42, 0.27, 0.95);

float map(vec3 p) {
    float d = min(p.y, sphere(p - BALL, 0.27));     // table, orange
    d = min(d, min(pear(p - PEAR), stalk(p - PEAR)));
    return min(d, min(bowl(p - BOWL), plums(p - BOWL)));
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

vec3 normalAt(vec3 p) {
    vec2 h = vec2(0.001, 0.0);
    return normalize(vec3(map(p + h.xyy) - map(p - h.xyy),
                          map(p + h.yxy) - map(p - h.yxy),
                          map(p + h.yyx) - map(p - h.yyx)));
}

// how much of the lamp does p see? 0 is none of it, 1 is all of it
float shadow(vec3 p, vec3 sun) {
    float seen = 1.0, t = 0.001;
    for (int i = 0; i < 100 && t < 6.0; i++) {
        float d = map(p + t * sun);
        if (d < 0.001) return 0.0;
        seen = min(seen, d / (0.4 * t));
        t += clamp(d, 0.01, 0.1);
    }
    return smoothstep(0.0, 1.0, seen);
}

// 1 in the open, less in a corner
float occlusion(vec3 p, vec3 n) {
    float lost = 0.0, w = 0.45;
    for (int i = 1; i <= 5; i++) {
        float h = 0.07 * float(i);
        lost += w * (1.0 - map(p + h * n) / h);
        w *= 0.6;
    }
    return clamp(1.0 - lost, 0.0, 1.0);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 ro = vec3(0.0, 1.8, 6.2);
    vec3 forward = normalize(vec3(-0.2, 0.6, 0.0) - ro);
    vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(right, forward);
    vec3 rd = normalize(p.x * right + p.y * up + ZOOM * forward);
    float a = 0.5 * time - 0.9;
    vec3 sun = normalize(vec3(sin(a), 1.2, cos(a)));

    vec3 col = vec3(0.0);
    float t = march(ro, rd);
    if (t <= FAR) {
        vec3 q = ro + t * rd, n = normalAt(q);
        float s = max(dot(n, sun), 0.0);
        s *= shadow(q + 0.002 * n, sun);
        vec3 above = vec3(0.14, 0.18, 0.25);
        vec3 below = vec3(0.08, 0.06, 0.05);
        col = s * vec3(0.75, 0.70, 0.60);
        col += occlusion(q, n) * mix(below, above, 0.5 + 0.5 * n.y);
        vec3 r = reflect(rd, n);
        col += 1.5 * s * pow(max(dot(r, sun), 0.0), 60.0);
    }
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
