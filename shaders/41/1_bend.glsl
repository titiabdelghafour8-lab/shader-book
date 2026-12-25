#version 150
uniform float time;
uniform vec2 resolution;
uniform vec4 mouse;              // KodeLife: Mouse Simple, vec4, Drag + Start, in pixels
out vec4 fragColor;

// ---- Light around a black hole that doesn't spin. Units: the horizon's radius r_s = 1. ----
// A light ray's path obeys, with u = 1/r and phi the angle in its plane (derived in the text),
//     u'' + u = 1.5 u^2.
// The same paths come out of an ordinary-looking force in flat 3D: x'' = -1.5 h^2 x / |x|^5, where
// h = |x cross x'| stays constant along the ray. So we trace rays as particles, with Runge-Kutta steps.
const float R_IN = 3.0, R_OUT = 12.0;     // the disc, in the plane y = 0, from the last stable orbit to 12

vec3 force(vec3 x, float h2) { float r = length(x); return -1.5 * h2 * x / (r * r * r * r * r); }

// Follow the ray from ro in direction rd. Returns 0 if it falls in, 1 if it escapes (rd then holds its
// final direction), 2 if it meets the disc (hit holds the point); crossings counts its passes through the
// disc's plane before that.
int traceRay(vec3 ro, inout vec3 rd, out vec3 hit, out int crossings, bool disc) {
    vec3 x = ro, v = rd;
    float h2 = dot(cross(x, v), cross(x, v));
    crossings = 0;
    for (int i = 0; i < 400; i++) {
        float r = length(x);
        float dt = clamp(0.06 * r, 0.02, 2.0);
        vec3 k1x = v,                 k1v = force(x, h2);
        vec3 k2x = v + 0.5 * dt * k1v, k2v = force(x + 0.5 * dt * k1x, h2);
        vec3 k3x = v + 0.5 * dt * k2v, k3v = force(x + 0.5 * dt * k2x, h2);
        vec3 k4x = v + dt * k3v,       k4v = force(x + dt * k3x, h2);
        vec3 xn = x + dt / 6.0 * (k1x + 2.0 * k2x + 2.0 * k3x + k4x);
        v += dt / 6.0 * (k1v + 2.0 * k2v + 2.0 * k3v + k4v);
        if (x.y * xn.y < 0.0) {                                // through the disc's plane
            vec3 p = mix(x, xn, x.y / (x.y - xn.y));
            float rp = length(p);
            if (disc && rp > R_IN && rp < R_OUT) { hit = p; return 2; }
            crossings++;
        }
        x = xn;
        if (length(x) < 1.0) return 0;                         // inside the horizon
        if (length(x) > 60.0 && dot(x, v) > 0.0) { rd = normalize(v); return 1; }
    }
    return 0;
}

// The sky: a faint grid of latitude and longitude, and stars, so that the bending shows.
float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec3 sky(vec3 d) {
    float lat = asin(clamp(d.y, -1.0, 1.0)), lon = atan(d.z, d.x);
    vec2 g = vec2(lon, lat) * 12.0 / 3.14159265;
    vec2 f = abs(fract(g) - 0.5);
    float line = smoothstep(0.47, 0.5, max(f.x, f.y));
    vec3 col = vec3(0.015, 0.02, 0.04) + 0.05 * line * vec3(0.4, 0.5, 1.0);
    vec2 cell = floor(vec2(lon, lat) * 60.0);
    float s = hash21(cell);
    if (s > 0.985) {
        vec2 c = (cell + 0.5 + 0.3 * vec2(hash21(cell + 1.3) - 0.5, hash21(cell + 2.7) - 0.5)) / 60.0;
        float d2 = length(vec2(lon, lat) - c) * 60.0;
        col += vec3(1.0, 0.9, 0.8) * smoothstep(0.25, 0.0, d2) * (s - 0.985) * 60.0;
    }
    return col;
}

// The camera: at distance D from the hole, a little above the disc, looking at the hole.
vec3 cameraRay(vec2 frag, float D, float elev, float az, out vec3 ro) {
    ro = D * vec3(cos(elev) * sin(az), sin(elev), cos(elev) * cos(az));
    vec3 fw = normalize(-ro), rt = normalize(cross(fw, vec3(0, 1, 0))), up = cross(rt, fw);
    vec2 uv = (frag - 0.5 * resolution) / resolution.y;
    return normalize(fw + 0.9 * (uv.x * rt + uv.y * up));
}

// A thin disc's glow: zero at the inner edge, highest a little outside it, falling as r^(-3/4) beyond.
float discTemperature(float r) { return pow(R_IN / r, 0.75) * pow(max(1.0 - sqrt(R_IN / r), 0.0), 0.25) * 2.2; }
// Roughly the color of a glowing body at temperature t (1: white, below: redder, above: bluer).
vec3 glowColor(float t) {
    vec3 c = mix(vec3(0.6, 0.08, 0.02), vec3(1.0, 0.45, 0.12), smoothstep(0.15, 0.5, t));
    c = mix(c, vec3(1.0, 0.85, 0.65), smoothstep(0.5, 1.0, t));
    c = mix(c, vec3(0.75, 0.82, 1.0), smoothstep(1.0, 1.8, t));
    return c;
}

// Light that turns: rays coming from the left, flat and parallel, at heights b from 1 to 5.5 (in units of the
// horizon's radius). Each is integrated from the left edge; a dot travels along it. The ray at b = 2.598
// (dashed circle: the photon sphere, r = 1.5) is the last one to escape: below it, rays fall in.
float segDist(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)); }
void main(void) {
    vec2 p = (gl_FragCoord.xy - 0.5 * resolution) / resolution.y * 16.0;
    float px = 16.0 / resolution.y;
    vec3 col = vec3(0.03, 0.03, 0.06);
    if (length(p) < 1.0) col = vec3(0.0);
    if (abs(length(p) - 1.0) < px) col = vec3(0.4);
    if (abs(length(p) - 1.5) < 0.6 * px && fract(atan(p.y, p.x) * 8.0) < 0.5) col = vec3(0.5, 0.5, 0.7);
    float travel = mod(time * 6.0, 60.0);                      // how far the dots have gone
    for (int k = 0; k < 10; k++) {
        float b = 1.0 + 0.5 * float(k);
        if (k == 3) b = 2.6;                                   // just above the last one that escapes
        vec2 x = vec2(-14.0 * resolution.x / resolution.y, b), v = vec2(1.0, 0.0);
        float h2 = b * b, s = 0.0;
        vec3 rc = k == 3 ? vec3(1.0, 0.85, 0.3) : (b < 2.6 ? vec3(1.0, 0.4, 0.3) : vec3(0.4, 0.75, 1.0));
        for (int i = 0; i < 260; i++) {
            float r = length(x);
            if (r < 1.0 || abs(x.x) > 16.0 * resolution.x / resolution.y || abs(x.y) > 9.0) break;
            float dt = clamp(0.05 * r, 0.03, 0.4);
            vec2 a = -1.5 * h2 * x / pow(r, 5.0);
            vec2 xm = x + 0.5 * dt * v, vm = v + 0.5 * dt * a;       // midpoint step
            float rm = length(xm);
            vec2 xn = x + dt * vm, vn = v + dt * (-1.5 * h2 * xm / pow(rm, 5.0));
            float d = segDist(p, x, xn);
            if (d < 0.8 * px) col = mix(col, rc, 0.8);
            if (s < travel && s + dt >= travel && length(p - x) < 4.0 * px) col = vec3(1.0);
            s += dt; x = xn; v = vn;
        }
    }
    fragColor = vec4(col, 1.0);
}
