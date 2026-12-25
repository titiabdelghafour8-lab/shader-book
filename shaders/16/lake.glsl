// The "photo" of chapter 16: a lake, a hill and mountains, ray marched as in chapters 20 and 21.
// The chapter's shaders read it as the picture textures/lake.jpg. To use this shader instead, put it in a
// first render pass and point the photo parameter at that pass (Previous Render Pass).
#version 150
uniform float time;
uniform vec2 resolution;
uniform float DEPTH_ONLY;   // 1: write the distance instead of the color, 16 bits split over red and green
out vec4 fragColor;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float ground(vec2 xz) {
    vec2 p = 0.08 * xz;
    float h = 0.0, a = 1.0;
    for (int k = 0; k < 8; k++) {
        h += a * (1.0 - abs(2.0 * noise(p) - 1.0));
        p = mat2(1.6, 1.2, -1.2, 1.6) * p + vec2(1.7, 9.2);
        a *= 0.45;
    }
    float far = smoothstep(10.0, 60.0, -xz.y);
    float shore = 4.5 * exp(-(pow(xz.x + 7.0, 2.0) + pow(xz.y - 3.0, 2.0)) / 40.0);   // a hill on the near left
    return mix(-2.5, 14.0 * exp(-pow((xz.x - 5.0) / 40.0, 2.0)) * (0.3 + 0.7 * h) + 1.0 * h, far) + 0.6 * h - 2.0 + shore;
}
vec3 normalAt(vec2 xz) {
    float e = 0.05;
    return normalize(vec3(ground(xz - vec2(e, 0.0)) - ground(xz + vec2(e, 0.0)), 2.0 * e, ground(xz - vec2(0.0, e)) - ground(xz + vec2(0.0, e))));
}
const vec3 SUN = normalize(vec3(0.42, 0.3, -0.86));
const float WATER = -1.6;
vec3 sky(vec3 d) {
    vec3 c = mix(vec3(0.7, 0.75, 0.85), vec3(0.2, 0.4, 0.85), smoothstep(-0.05, 0.4, d.y));
    c += vec3(1.0, 0.7, 0.4) * pow(max(dot(d, SUN), 0.0), 48.0) * 0.25 + vec3(1.0, 0.9, 0.7) * smoothstep(0.99965, 0.9997, dot(d, SUN)) * 30.0;
    return c;
}
float march(vec3 ro, vec3 rd, float tmax) {
    float t = 0.1;
    for (int i = 0; i < 900; i++) {
        vec3 p = ro + t * rd;
        float h = p.y - ground(p.xz);
        if (h < 0.001 * t) return t;
        t += max(0.25 * h, 0.002 * t);
        if (t > tmax) break;
    }
    return -1.0;
}
vec3 shade(vec3 p, vec3 rd, float t) {
    vec3 n = normalAt(p.xz);
    float sh = march(p + 0.15 * n, SUN, 60.0) > 0.0 ? 0.0 : 1.0;
    vec3 rock = vec3(0.35, 0.3, 0.27), grass = vec3(0.15, 0.3, 0.08), snow = vec3(0.95);
    vec3 base = mix(rock, grass, smoothstep(0.7, 0.85, n.y) * (1.0 - smoothstep(2.0, 6.0, p.y)));
    base = mix(base, snow, smoothstep(0.55, 0.75, n.y) * smoothstep(7.0, 9.0, p.y));
    base *= 0.8 + 0.4 * noise(4.0 * p.xz);
    float flowers = step(0.82, noise(9.0 * p.xz)) * smoothstep(0.85, 0.95, n.y) * step(p.y, 2.0);
    base = mix(base, mix(vec3(0.9, 0.15, 0.1), vec3(0.95, 0.8, 0.1), step(0.5, noise(3.0 * p.xz + 5.0))), flowers);
    vec3 col = base * (vec3(1.3, 1.1, 0.9) * 1.8 * max(dot(n, SUN), 0.0) * sh + 0.25 * vec3(0.4, 0.55, 0.8) * (0.5 + 0.5 * n.y));
    return mix(col, sky(rd), 1.0 - exp(-0.006 * t));
}

void main(void) {
    vec2 q = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 ro = vec3(0.0, 0.2, 12.0);
    vec3 f = normalize(vec3(0.05, 0.05, -1.0)), r = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u = cross(r, f);
    vec3 rd = normalize(1.6 * f + q.x * r + q.y * u);
    float t = march(ro, rd, 200.0);
    float tw = rd.y < 0.0 ? (WATER - ro.y) / rd.y : 1e9;
    vec3 col; float depth;
    if (tw < (t < 0.0 ? 1e9 : t)) {           // the lake: a reflection, darkened, with small waves
        vec3 p = ro + tw * rd;
        vec3 n = normalize(vec3(0.03 * (noise(3.0 * p.xz) - 0.5), 1.0, 0.03 * (noise(3.0 * p.xz + 7.0) - 0.5)));
        vec3 rr = reflect(rd, n);
        float t2 = march(p + 0.01 * rr, rr, 200.0);
        vec3 refl = t2 > 0.0 ? shade(p + t2 * rr, rr, t2 + tw) : sky(rr);
        float fres = 0.05 + 0.95 * pow(1.0 - max(-rd.y, 0.0), 5.0);
        col = mix(vec3(0.02, 0.05, 0.06), refl, fres);
        col = mix(col, sky(rd), 1.0 - exp(-0.006 * tw));
        depth = tw;
    } else if (t > 0.0) {
        col = shade(ro + t * rd, rd, t);
        depth = t;
    } else {
        col = sky(rd);
        depth = 200.0;
    }
    col = col / (1.0 + col);                 // chapter 2's Reinhard
    col = pow(col * 1.3, vec3(1.0 / 2.2));
    float d = 255.0 * clamp(depth / 200.0, 0.0, 1.0);
    fragColor = DEPTH_ONLY > 0.5 ? vec4(floor(d) / 255.0, fract(d), 0.0, 1.0) : vec4(col, 1.0);
}
