#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const int PANES = 6;
// pane k: a center, two half-sides along which it extends, a color. Some cross each other
void pane(int k, out vec3 c, out vec3 a, out vec3 b, out vec3 col) {
    float t = 0.4 * time + 1.047 * float(k);
    c = vec3(0.9 * cos(t), 0.0, 0.9 * sin(t) * 0.5);
    float tilt = 0.7 * sin(0.5 * time + float(k));
    a = 0.8 * vec3(cos(t + 1.2), 0.0, sin(t + 1.2));
    b = 0.6 * normalize(vec3(0.0, cos(tilt), sin(tilt)));
    col = 0.5 + 0.5 * cos(6.2832 * (float(k) / 6.0 + vec3(0.0, 0.33, 0.67)));
}
// where a ray meets pane k: the distance along the ray, or -1
float hit(int k, vec3 ro, vec3 rd) {
    vec3 c, a, b, col; pane(k, c, a, b, col);
    vec3 n = cross(a, b);
    float t = dot(c - ro, n) / dot(rd, n);
    vec3 q = ro + t * rd - c;
    float u = dot(q, a) / dot(a, a), v = dot(q, b) / dot(b, b);
    return (t > 0.0 && abs(u) < 1.0 && abs(v) < 1.0) ? t : -1.0;
}

void main(void) {
    bool right = gl_FragCoord.x > 0.5 * resolution.x;
    vec2 p = (gl_FragCoord.xy - vec2(right ? 0.75 : 0.25, 0.5) * resolution) / resolution.y * 2.0;
    vec3 ro = vec3(0.0, 0.3, 3.2), rd = normalize(vec3(p, -1.6) - vec3(0.0, 0.08, 0.0));
    // all the panes this pixel sees, with their distances
    float ts[PANES]; int ks[PANES]; int n = 0;
    for (int k = 0; k < PANES; k++) {
        float t = hit(k, ro, rd);
        if (t > 0.0) { ts[n] = t; ks[n] = k; n++; }
    }
    if (right) {                             // sort them, nearest first: insertion sort, a few at most
        for (int i = 1; i < PANES; i++) {
            if (i >= n) break;
            float t = ts[i]; int k = ks[i]; int j = i - 1;
            while (j >= 0 && ts[j] > t) { ts[j + 1] = ts[j]; ks[j + 1] = ks[j]; j--; }
            ts[j + 1] = t; ks[j + 1] = k;
        }
    }
    // composite front to back: the result so far is in front of each next layer
    vec4 acc = vec4(0.0);
    for (int i = 0; i < PANES; i++) {
        if (i >= n) break;
        vec3 c, a, b, col; pane(ks[i], c, a, b, col);
        vec4 layer = vec4(col * 0.65, 0.65);
        acc += (1.0 - acc.a) * layer;        // acc over layer
    }
    vec3 bg = pow(vec3(0.05, 0.06, 0.1), vec3(2.2));
    vec3 outc = acc.rgb + (1.0 - acc.a) * bg;
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.5) outc = vec3(1.0);
    fragColor = vec4(pow(outc, vec3(1.0 / 2.2)), 1.0);
}
