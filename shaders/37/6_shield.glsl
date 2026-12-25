#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// A shield: a bubble drawn added on top of the scene (blend_add in Godot), brightest where you see it edge
// on (Fresnel), with a pattern of hexagons, a glow where it cuts into the ground and the rock, and ripples
// where it's hit. Both its near and far sides are drawn, as Godot does with culling off.
const vec3 C = vec3(0.0, 0.0, 0.0);                           // the bubble's center, half under the ground
const float R = 1.6;

float scene(vec3 p, out int id) {
    vec3 q = p - vec3(0.0, 0.35, 0.0);                          // the "ship": a rounded box
    vec3 d = abs(q) - vec3(0.55, 0.22, 0.3);
    float ship = length(max(d, 0.0)) + min(max(d.x, max(d.y, d.z)), 0.0) - 0.1;
    float rock = length((p - vec3(1.55, 0.0, -0.3)) * vec3(1.0, 1.4, 1.0)) - 0.45;   // a rock on the edge
    float dd = p.y; id = 0;
    if (ship < dd) { dd = ship; id = 1; }
    if (rock < dd) { dd = rock; id = 2; }
    return dd;
}
vec3 drawScene(vec3 ro, vec3 rd, out float tHit) {
    float t = 0.0; int id = -1;
    for (int i = 0; i < 128; i++) { int k; float d = scene(ro + t * rd, k); if (d < 1e-3) { id = k; break; } t += d; if (t > 40.0) break; }
    tHit = id < 0 ? 1e9 : t;
    if (id < 0) return vec3(0.05, 0.06, 0.1);
    vec3 p = ro + t * rd; int k; vec2 e = vec2(1e-3, 0.0);
    vec3 n = normalize(vec3(scene(p + e.xyy, k) - scene(p - e.xyy, k), scene(p + e.yxy, k) - scene(p - e.yxy, k), scene(p + e.yyx, k) - scene(p - e.yyx, k)));
    vec3 base = id == 0 ? vec3(0.22, 0.2, 0.18) : id == 1 ? vec3(0.6, 0.62, 0.68) : vec3(0.35, 0.3, 0.27);
    return base * (0.2 + 0.8 * max(dot(n, normalize(vec3(0.4, 0.9, 0.2))), 0.0));
}

// Hexagons: the distance to the nearest hexagon's edge, on a plane (two staggered grids, keep the nearer center).
float hexEdge(vec2 p) {
    const vec2 s = vec2(1.0, 1.7320508);
    vec2 a = mod(p, s) - 0.5 * s, b = mod(p - 0.5 * s, s) - 0.5 * s;
    vec2 g = dot(a, a) < dot(b, b) ? a : b;
    vec2 h = abs(g);
    return 0.5 - max(dot(h, s * 0.5), h.x);                     // 0 on the edge
}

// The bubble's light at a point of its surface (n: the outward direction, from the center).
vec3 shieldAt(vec3 n, vec3 rd, float thick, float t) {
    float fres = pow(1.0 - abs(dot(n, rd)), 3.0);
    vec2 sp = vec2(atan(n.z, n.x) * 3.0, asin(clamp(n.y, -1.0, 1.0)) * 6.0);   // hexagons by longitude and latitude
    float hex = smoothstep(0.06, 0.0, hexEdge(sp));
    float cut = thick > 0.0 ? exp(-10.0 * thick) : 0.0;          // where the scene is just behind the surface
    float ripple = 0.0;
    for (int k = 0; k < 3; k++) {                                // the last three hits, one every 1.2 s
        float n0 = floor(t / 1.2) - float(k);
        float age = t - 1.2 * n0;
        vec3 hit = normalize(vec3(sin(n0 * 12.9), 0.3 + 0.6 * fract(sin(n0 * 4.1) * 43.7), cos(n0 * 12.9)));
        float ang = acos(clamp(dot(n, hit), -1.0, 1.0));
        ripple += smoothstep(0.12, 0.0, abs(ang - 1.6 * age)) * exp(-1.5 * age) + 2.0 * exp(-20.0 * ang) * exp(-4.0 * age);
    }
    return vec3(0.25, 0.65, 1.0) * (0.06 + 0.9 * fres + 0.25 * hex * (0.3 + fres) + 1.2 * cut + ripple);
}

void main(void) {
    vec2 uv = (gl_FragCoord.xy - 0.5 * resolution) / resolution.y;
    float a = 0.3 * time;
    vec3 ro = vec3(4.2 * sin(a), 1.9, 4.2 * cos(a)), ta = vec3(0.0, 0.3, 0.0);
    vec3 fw = normalize(ta - ro), rt = normalize(cross(fw, vec3(0, 1, 0)));
    vec3 rd = normalize(fw + uv.x * rt + uv.y * cross(rt, fw));
    float tScene;
    vec3 col = drawScene(ro, rd, tScene);
    // The two surfaces of the bubble along the ray, each added if it is in front of the scene.
    vec3 oc = ro - C;
    float b = dot(oc, rd), h = b * b - dot(oc, oc) + R * R;
    if (h > 0.0) {
        float s = sqrt(h);
        for (int k = 0; k < 2; k++) {
            float t = k == 0 ? -b - s : -b + s;
            vec3 p = ro + t * rd;
            if (t > 0.0 && t < tScene && p.y > 0.0) col += shieldAt(normalize(p - C), rd, tScene - t, time);
        }
    }
    fragColor = vec4(1.0 - exp(-1.3 * col), 1.0);
}
