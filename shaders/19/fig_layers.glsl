#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ZOOM = 4.0;
const float FAR = 40.0;
float steps;
float part;                     // which strip of the picture: 0 to 4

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

int what(vec3 p) {
    float d = map(p) + 0.0001;
    if (p.y < d) return 0;
    if (pear(p - PEAR) < d) return 1;
    if (stalk(p - PEAR) < d) return 2;
    if (bowl(p - BOWL) < d) return 3;
    if (plums(p - BOWL) < d) return 4;
    return 5;
}
vec3 paint(vec3 p) {
    int m = what(p);
    if (m == 0) return vec3(0.030, 0.011, 0.005);
    if (m == 1) {                                 // green, with a blush
        float s = smoothstep(-0.2, 0.5, p.x - PEAR.x + 0.3 * p.y - 0.2);
        return mix(vec3(0.34, 0.38, 0.03), vec3(0.45, 0.10, 0.02), s);
    }
    if (m == 2) return vec3(0.08, 0.04, 0.02);
    if (m == 3) return vec3(0.02, 0.10, 0.22);
    if (m == 4) return vec3(0.16, 0.010, 0.035);
    return vec3(0.75, 0.22, 0.015);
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

const vec3 SUN = vec3(-0.592, 0.70, 0.40);          // length 1
const vec3 WARM = vec3(1.0, 0.92, 0.80);
const vec3 WALL = vec3(0.022, 0.030, 0.036);

// what a ray sees when it hits nothing: a wall, a ceiling, a window
vec3 sky(vec3 rd) {
    vec3 col = mix(WALL, vec3(0.30, 0.34, 0.42), max(rd.y, 0.0));
    float z = dot(rd, SUN);
    if (z <= 0.0) return col;
    vec3 a = normalize(cross(SUN, vec3(0.0, 1.0, 0.0)));
    vec2 q = abs(vec2(dot(rd, a), dot(rd, cross(a, SUN)))) / z;
    float edge = max(q.x - 0.21, q.y - 0.27);        // a box
    float glass = 1.0 - smoothstep(-0.02, 0.02, edge);
    glass *= smoothstep(0.015, 0.035, min(q.x, q.y)); // the cross
    return col + 12.0 * glass * WARM;
}
vec3 fog(vec3 col, float t) {
    return mix(WALL, col, exp(-0.02 * t * t));
}
// everything a point sends back, except the mirror
vec3 lit(vec3 p, vec3 n) {
    float s = max(dot(n, SUN), 0.0) * shadow(p + 0.002 * n, SUN);
    vec3 above = vec3(0.24, 0.30, 0.40), below = vec3(0.16, 0.10, 0.07);
    vec3 light = 2.3 * s * WARM;
    light += occlusion(p, n) * mix(below, above, 0.5 + 0.5 * n.y);
    if (part < 0.5) return 0.3 * n + 0.3;
    if (part < 1.5) return 0.35 * 2.3 * s * WARM;
    return (part < 3.5 ? vec3(0.35) : paint(p)) * light;
}
vec3 view(vec3 ro, vec3 rd) {
    float t = march(ro, rd);
    if (t > FAR) return sky(rd);
    vec3 p = ro + t * rd, n = normalAt(p);

    vec3 r = reflect(rd, n), start = p + 0.002 * n;  // one bounce
    float u = march(start, r);
    vec3 q = start + u * r;
    vec3 seen = u <= FAR ? fog(lit(q, normalAt(q)), u) : sky(r);

    float F = 0.04 + 0.96 * pow(1.0 - max(dot(n, -rd), 0.0), 5.0);
    if (part < 2.5) F = 0.0;
    return fog(mix(lit(p, n), seen, F), max(t - 6.0, 0.0));
}
void main(void) {
    float a = 0.15 * sin(0.3 * time);
    vec3 ro = vec3(6.2 * sin(a), 1.8, 6.2 * cos(a));
    vec3 forward = normalize(vec3(-0.2, 0.6, 0.0) - ro);
    vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(right, forward);
    vec3 col = vec3(0.0);
    vec2 g = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    part = clamp(floor((g.x + 1.05) / 0.42), 0.0, 4.0);
    for (int i = 0; i < 4; i++) {                 // four rays per pixel
        vec2 f = gl_FragCoord.xy + 0.5 * vec2(i % 2, i / 2) - 0.25;
        vec2 p = (2.0 * f - resolution) / resolution.y;
        vec3 rd = normalize(p.x * right + p.y * up + ZOOM * forward);
        col += 0.25 * min(view(ro, rd), 1.0);
    }
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
