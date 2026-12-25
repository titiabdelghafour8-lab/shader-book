#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// A portal, as a game makes one: a second camera draws the other world, and the portal's surface shows
// that drawing at the same place on the screen, so that the other world lines up with your view. Here,
// in one pass: every pixel whose ray meets the disc inside the ring draws the other world, along a ray
// through a slightly shifted pixel, which makes the swirl near the rim (portal.gdshader does the same
// shift on the screen texture's coordinates).
const vec3 RING = vec3(0.0, 1.25, 0.0);                       // the ring's center; it stands in the plane z = 0
const float R = 1.1;

float pillar(vec3 p, vec2 c) { vec2 d = abs(p.xz - c) - 0.18; return max(length(max(d, 0.0)) + min(max(d.x, d.y), 0.0), p.y - 2.8); }
float worldA(vec3 p, out int id) {
    vec3 q = p - RING;
    float ring = length(vec2(length(q.xy) - R, q.z)) - 0.1;
    float pil = min(min(pillar(p, vec2(-2.6, -1.5)), pillar(p, vec2(2.6, -1.5))), min(pillar(p, vec2(-2.6, 1.8)), pillar(p, vec2(2.6, 1.8))));
    float d = p.y; id = 0;
    if (pil < d) { d = pil; id = 1; }
    if (ring < d) { d = ring; id = 2; }
    return d;
}
vec3 shadeA(vec3 ro, vec3 rd, out float tHit) {
    float t = 0.0; int id = -1;
    for (int i = 0; i < 128; i++) { int k; float d = worldA(ro + t * rd, k); if (d < 1e-3) { id = k; break; } t += d; if (t > 40.0) break; }
    tHit = id < 0 ? 1e9 : t;
    if (id < 0) return mix(vec3(0.55, 0.6, 0.7), vec3(0.25, 0.3, 0.45), clamp(rd.y * 2.0, 0.0, 1.0));
    vec3 p = ro + t * rd; int k;
    vec2 e = vec2(1e-3, 0.0);
    vec3 n = normalize(vec3(worldA(p + e.xyy, k) - worldA(p - e.xyy, k), worldA(p + e.yxy, k) - worldA(p - e.yxy, k), worldA(p + e.yyx, k) - worldA(p - e.yyx, k)));
    vec3 l = normalize(vec3(0.4, 0.8, 0.5));
    vec3 base = id == 0 ? vec3(0.35 + 0.15 * mod(floor(p.x) + floor(p.z), 2.0)) * vec3(0.8, 0.85, 1.0)
              : id == 1 ? vec3(0.6, 0.6, 0.65) : vec3(0.15, 0.6, 1.0);
    vec3 c = base * (0.3 + 0.7 * max(dot(n, l), 0.0));
    if (id == 2) c += vec3(0.2, 0.6, 1.0) * 0.6;                // the ring glows a little
    return mix(c, vec3(0.55, 0.6, 0.7), 1.0 - exp(-0.03 * t));
}
// The other world: dunes under an evening sky.
vec3 shadeB(vec3 ro, vec3 rd) {
    vec3 sunDir = normalize(vec3(0.0, 0.12, -1.0));
    vec3 col = mix(vec3(1.0, 0.55, 0.3), vec3(0.3, 0.15, 0.4), clamp(rd.y * 2.5, 0.0, 1.0));
    col += vec3(1.0, 0.8, 0.5) * smoothstep(0.995, 0.997, dot(rd, sunDir)) + vec3(0.6, 0.3, 0.1) * pow(max(dot(rd, sunDir), 0.0), 30.0);
    if (rd.y < 0.0) {
        float t = 0.0;
        for (int i = 0; i < 100; i++) {
            vec3 p = ro + t * rd;
            float h = p.y - (0.25 * sin(0.7 * p.x + 0.4 * sin(0.5 * p.z)) + 0.15 * sin(1.3 * p.z - 0.3 * p.x));
            if (h < 1e-3) break;
            t += 0.5 * h;
            if (t > 60.0) break;
        }
        if (t < 60.0) {
            vec3 p = ro + t * rd;
            float shade = 0.5 + 0.5 * sin(0.7 * p.x + 0.4 * sin(0.5 * p.z) + 1.2);
            col = mix(vec3(0.8, 0.45, 0.25) * (0.5 + 0.5 * shade), col, 1.0 - exp(-0.04 * t));
        }
    }
    return col;
}
vec3 camRay(vec2 frag, vec3 ro, vec3 ta) {
    vec2 uv = (frag - 0.5 * resolution) / resolution.y;
    vec3 fw = normalize(ta - ro), rt = normalize(cross(fw, vec3(0, 1, 0)));
    return normalize(fw + uv.x * rt + uv.y * cross(rt, fw));
}

void main(void) {
    float a = 0.7 * sin(0.3 * time);
    vec3 ro = vec3(3.6 * sin(a), 1.5, 3.6 * cos(a)), ta = vec3(0.0, 1.2, 0.0);
    vec3 rd = camRay(gl_FragCoord.xy, ro, ta);
    float tA;
    vec3 col = shadeA(ro, rd, tA);
    float tP = -ro.z / rd.z;                                  // where the ray crosses the portal's plane
    vec3 p = ro + tP * rd;
    float r = length(p.xy - RING.xy) / R;
    if (tP > 0.0 && tP < tA && r < 1.0) {
        // The swirl: shift the pixel along the rim, more near the rim, turning with time.
        vec2 dir = normalize(p.xy - RING.xy);
        float rim = smoothstep(0.55, 1.0, r);
        vec2 shift = 40.0 * rim * vec2(-dir.y, dir.x) * sin(3.0 * time + 6.0 * r);
        col = shadeB(ro, camRay(gl_FragCoord.xy + shift, ro, ta));
        col += vec3(0.3, 0.7, 1.0) * pow(rim, 3.0);            // light at the edge
    }
    fragColor = vec4(col, 1.0);
}
