#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;


// ---- The scene: a small still life, drawn by ray marching (chapter 18) ----
// A ground, a ball, a ring standing up, a rounded box and a cone. Every style in this chapter draws
// these same shapes; only what it does with the light, the normal and the depth changes.
float sdBox(vec3 p, vec3 b, float r) { vec3 q = abs(p) - b; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r; }
float sdTorus(vec3 p, vec2 t) { return length(vec2(length(p.xz) - t.x, p.y)) - t.y; }
float sdCone(vec3 p, float h, float r) {                  // a cone with its tip at the top, base radius r at y = 0
    vec2 q = vec2(length(p.xz), p.y), a = vec2(r, 0.0), b = vec2(0.0, h);
    vec2 e = b - a, w = q - a;
    vec2 d1 = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0), d2 = vec2(q.x - min(q.x, r), q.y);
    float s = (q.y > 0.0 && q.x * h < (h - q.y) * r) ? -1.0 : 1.0;
    return s * sqrt(min(dot(d1, d1), dot(d2, d2)));
}
float map(vec3 p, out int id) {
    float d = p.y; id = 0;                                       // the ground
    float s = length(p - vec3(-0.9, 0.5, 0.2)) - 0.5;            if (s < d) { d = s; id = 1; }   // ball
    vec3 q = p - vec3(0.55, 0.45, 0.45); q = vec3(q.x, q.z, -q.y);  // the ring stands up
    s = sdTorus(q, vec2(0.35, 0.1));                              if (s < d) { d = s; id = 2; }
    s = sdBox(p - vec3(0.15, 0.3, -0.75), vec3(0.45, 0.25, 0.25), 0.05); if (s < d) { d = s; id = 3; }   // box
    s = sdCone(p - vec3(1.35, 0.0, -0.3), 0.9, 0.35);            if (s < d) { d = s; id = 4; }   // cone
    return d;
}
float map(vec3 p) { int id; return map(p, id); }
vec3 normalAt(vec3 p) {
    vec2 e = vec2(1e-3, 0.0);
    return normalize(vec3(map(p + e.xyy) - map(p - e.xyy), map(p + e.yxy) - map(p - e.yxy), map(p + e.yyx) - map(p - e.yyx)));
}
// what a ray sees: t (the distance, 1e9 if it hits nothing), the shape's id, and how close it came
struct Hit { float t; int id; float closest; };
Hit march(vec3 ro, vec3 rd) {
    Hit h = Hit(1e9, -1, 1e9);
    float t = 0.0;
    for (int i = 0; i < 160; i++) {
        int id;
        float d = map(ro + t * rd, id);
        if (id != 0) h.closest = min(h.closest, d / max(t, 1e-3));   // as an angle, for outlines and edges
        if (d < 1e-4 * (1.0 + t)) { h.t = t; h.id = id; break; }
        t += d;
        if (t > 30.0) break;
    }
    return h;
}
float shadow(vec3 p, vec3 l) {                                 // 1 lit, 0 in shadow (sharp)
    float t = 0.02;
    for (int i = 0; i < 80; i++) { float d = map(p + t * l); if (d < 1e-4) return 0.0; t += d; if (t > 10.0) break; }
    return 1.0;
}
const vec3 LIGHT = normalize(vec3(-0.6, 0.8, 0.5));
// the camera turns slowly around the still life
vec3 camera(vec2 frag, out vec3 ro) {
    float a = 0.25 * sin(0.2 * time);
    ro = vec3(2.9 * sin(a), 1.6, 2.9 * cos(a));
    vec3 f = normalize(vec3(0.2, 0.3, -0.15) - ro), r = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u = cross(r, f);
    vec2 q = (2.0 * frag - resolution) / resolution.y;
    return normalize(1.9 * f + q.x * r + q.y * u);
}
// everything a style needs about one pixel: depth, normal, id, n.v, light, shadow
struct Look { float t; int id; vec3 p, n, v; float nv, nl, lit, closest; };
Look look(vec2 frag) {
    vec3 ro, rd = camera(frag, ro);
    Hit h = march(ro, rd);
    Look k;
    k.t = h.t; k.id = h.id; k.closest = h.closest; k.v = -rd;
    k.p = ro + min(h.t, 30.0) * rd;
    k.n = h.id >= 0 ? normalAt(k.p) : vec3(0.0, 1.0, 0.0);
    k.nv = dot(k.n, k.v);
    k.nl = dot(k.n, LIGHT);
    k.lit = h.id >= 0 && k.nl > 0.0 ? shadow(k.p + 2e-3 * k.n, LIGHT) : 0.0;
    return k;
}
vec3 baseColor(int id) {
    if (id == 0) return vec3(0.85, 0.8, 0.7);
    if (id == 1) return vec3(0.9, 0.35, 0.25);
    if (id == 2) return vec3(0.95, 0.75, 0.2);
    if (id == 3) return vec3(0.3, 0.55, 0.85);
    if (id == 4) return vec3(0.35, 0.7, 0.45);
    return vec3(0.0);
}
// outlines, from the pixel and its right and upper neighbors: the shape changes (another id, or a big
// jump in depth), or n.v crosses 0 (the contour), or the normal turns sharply (a crease)
float outline(Look a, Look b, Look c, float width) {
    float line = 0.0;
    for (int k = 0; k < 2; k++) {
        Look o = b;                                      // (WebGL allows no ?: between structures)
        if (k == 1) o = c;
        if (o.id != a.id) line = 1.0;
        else if (a.id >= 0) {
            if (abs(o.t - a.t) > 0.05 * a.t) line = 1.0;                       // a fold hides another part
            if (dot(o.n, a.n) < 0.8) line = max(line, 0.8);                    // a crease
        }
    }
    // the contour: where n.v reaches 0. Its slope across pixels sets the width, in pixels
    if (a.id >= 0) {
        float slope = max(abs(b.nv - a.nv), abs(c.nv - a.nv)) + 1e-4;
        line = max(line, clamp(width - a.nv / slope, 0.0, 1.0));
    }
    return line;
}

// Medium: how many steps chapter 34's rays really take. Blue: few. Red: the maximum, 160. The rays
// that graze a shape, along its outline, crawl: each step can only be as long as the distance to the
// nearest surface, and that distance stays small all along the edge.
void main(void) {
    vec3 ro, rd = camera(gl_FragCoord.xy, ro);
    float t = 0.0;
    int n = 0;
    for (int i = 0; i < 160; i++) {
        n = i + 1;
        float d = map(ro + t * rd);
        if (d < 1e-4 * (1.0 + t)) break;
        t += d;
        if (t > 30.0) break;
    }
    float x = float(n) / 160.0;
    vec3 col = clamp(vec3(1.5 * x - 0.2, 1.0 - abs(2.0 * x - 0.8) * 1.3, 1.2 - 2.0 * x), 0.0, 1.0);
    fragColor = vec4(col, 1.0);
}
