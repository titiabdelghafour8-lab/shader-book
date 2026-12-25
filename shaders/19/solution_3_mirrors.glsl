#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ZOOM = 5.0;
const float FAR = 40.0;
float steps;

// four balls of radius 1, each one touching the three others
const vec3 A = 0.70710678 * vec3( 1.0,  1.0,  1.0);
const vec3 B = 0.70710678 * vec3( 1.0, -1.0, -1.0);
const vec3 C = 0.70710678 * vec3(-1.0,  1.0, -1.0);
const vec3 D = 0.70710678 * vec3(-1.0, -1.0,  1.0);
float sphere(vec3 p, float r) { return length(p) - r; }
float map(vec3 p) {
    return min(min(sphere(p - A, 1.0), sphere(p - B, 1.0)),
               min(sphere(p - C, 1.0), sphere(p - D, 1.0)));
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

// one color for each of the four openings
vec3 sky(vec3 rd) {
    vec4 s = -vec4(dot(rd, A), dot(rd, B), dot(rd, C), dot(rd, D));
    float m = max(max(s.x, s.y), max(s.z, s.w));
    vec3 col = s.x == m ? vec3(0.02, 0.05, 0.12)
             : s.y == m ? vec3(0.95, 0.45, 0.05)
             : s.z == m ? vec3(0.05, 0.45, 0.75)
                        : vec3(0.85, 0.80, 0.65);
    return col * (0.6 + 0.4 * m);
}
vec3 view(vec3 ro, vec3 rd) {
    float keep = 1.0;
    for (int i = 0; i < 20; i++) {             // up to 20 bounces
        float t = march(ro, rd);
        if (t > FAR) break;
        vec3 q = ro + t * rd, n = normalAt(q);
        ro = q + 0.002 * n;
        rd = reflect(rd, n);
        keep *= 0.92;                          // each mirror eats 8 %
    }
    return keep * sky(rd);
}
void main(void) {
    float a = 0.12 * sin(0.4 * time);
    vec3 forward = normalize(vec3(1.0 + a, 1.0 - a, 1.0));
    vec3 ro = -4.0 * forward;
    vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(right, forward);
    vec3 col = vec3(0.0);
    for (int i = 0; i < 4; i++) {
        vec2 f = gl_FragCoord.xy + 0.5 * vec2(i % 2, i / 2) - 0.25;
        vec2 p = (2.0 * f - resolution) / resolution.y;
        vec3 rd = normalize(p.x * right + p.y * up + ZOOM * forward);
        col += 0.25 * view(ro, rd);
    }
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
