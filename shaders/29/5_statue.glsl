#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;     // KodeLife's Previous Frame, at RGBA 32F: the running average so far
out vec4 fragColor;

// random numbers: a hash (PCG), stepped along a state that each pixel owns
uint pcg(uint v) {
    uint s = v * 747796405u + 2891336453u;
    uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
    return (w >> 22u) ^ w;
}
uint seed;
float rnd() { seed = pcg(seed); return float(seed >> 8u) / 16777216.0; }
vec3 tone(vec3 x) { return x / (1.0 + x); }      // keeps bright values below 1
vec3 untone(vec3 y) { return y / max(1.0 - y, 1e-4); }

// add one more value to this pixel's average; the memory holds the average with the display's gamma
// (after a curve that keeps bright values below 1) and the number of samples in alpha
vec4 accumulate(vec3 value, int maxSamples) {
    vec4 old = texelFetch(prevFrame, ivec2(gl_FragCoord.xy), 0);
    float n = old.a;
    if (n >= float(maxSamples)) return old;
    vec3 avg = n < 0.5 ? value : mix(untone(pow(old.rgb, vec3(2.2))), value, 1.0 / (n + 1.0));
    return vec4(pow(tone(avg), vec3(1.0 / 2.2)), n + 1.0);
}

// The finale: a marble bust in a dark studio. Each path starts at the eye; at the marble it reflects
// (Fresnel, polished stone) or goes in; inside, it wanders, one color at a time, until it comes out
// somewhere else; outside, it ends on the studio's lights or its darkness. Real marble (Jensen and
// colleagues: sigma_s' = 2.19, 2.62, 3.00 per mm, sigma_a = 0.0021, 0.0041, 0.0071 per mm) is used
// 10 times clearer, to keep the walks short.
// Left half: the same stone as if light couldn't enter it: a matte surface under the polish.
const vec3 SIGMA_S = vec3(2.19, 2.62, 3.00) * 100.0, SIGMA_A = vec3(0.0021, 0.0041, 0.0071) * 100.0;  // per m
const vec3 MATTE = vec3(0.86, 0.85, 0.83);       // the matte stand-in's color
bool OPAQUE = false;
const float ETA = 1.5;
float smin(float a, float b, float k) { float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0); return mix(b, a, h) - k * h * (1.0 - h); }
float ellipsoid(vec3 p, vec3 r) { float k0 = length(p / r), k1 = length(p / (r * r)); return k0 * (k0 - 1.0) / k1; }
float capsule(vec3 p, vec3 a, vec3 b, float r) { vec3 pa = p - a, ba = b - a; return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)) - r; }
float sdf(vec3 p) {                                 // a bust, in meters: chest, neck, head, nose
    float d = ellipsoid(p - vec3(0.0, 0.3, 0.0), vec3(0.23, 0.13, 0.12));
    d = smin(d, capsule(p, vec3(0.0, 0.38, -0.01), vec3(0.0, 0.55, 0.01), 0.05), 0.16);
    d = smin(d, ellipsoid(p - vec3(0.0, 0.665, 0.01), vec3(0.085, 0.112, 0.1)), 0.035);
    d = smin(d, ellipsoid(p - vec3(0.0, 0.655, 0.105), vec3(0.015, 0.03, 0.026)), 0.012);
    d = smin(d, ellipsoid(p - vec3(0.0, 0.59, 0.07), vec3(0.04, 0.028, 0.035)), 0.025);      // chin
    vec3 e = vec3(abs(p.x) - 0.034, p.y - 0.682, p.z - 0.085);
    d = -smin(-d, ellipsoid(e, vec3(0.022, 0.014, 0.018)), 0.012);   // eye sockets, carved out
    return max(d, 0.17 - p.y);                      // cut flat at the bottom
}
vec3 gradient(vec3 p) {
    vec2 e = vec2(1e-4, 0.0);
    return normalize(vec3(sdf(p + e.xyy) - sdf(p - e.xyy), sdf(p + e.yxy) - sdf(p - e.yxy), sdf(p + e.yyx) - sdf(p - e.yyx)));
}
// the studio: dark, a bright softbox above and behind, and a dimmer warm one in front on the right
vec3 studio(vec3 d) {
    vec3 c = vec3(0.004, 0.004, 0.005) * (0.5 + 0.5 * d.y);
    c += vec3(6.0, 6.2, 6.6) * smoothstep(0.86, 0.94, dot(d, normalize(vec3(-0.25, 0.75, -0.6))));   // behind, above
    c += vec3(1.6, 1.35, 1.05) * smoothstep(0.9, 0.96, dot(d, normalize(vec3(0.8, 0.35, 0.5))));     // in front
    return c;
}
float fresnel(float cosI, float etaI, float etaT) {
    float sinT = etaI / etaT * sqrt(max(1.0 - cosI * cosI, 0.0));
    if (sinT >= 1.0) return 1.0;
    float cosT = sqrt(1.0 - sinT * sinT);
    float rs = (etaI * cosI - etaT * cosT) / (etaI * cosI + etaT * cosT);
    float rp = (etaT * cosI - etaI * cosT) / (etaT * cosI + etaI * cosT);
    return 0.5 * (rs * rs + rp * rp);
}
vec3 isotropic() {
    float z = 2.0 * rnd() - 1.0, phi = 2.0 * 3.14159265 * rnd(), r = sqrt(max(1.0 - z * z, 0.0));
    return vec3(r * cos(phi), z, r * sin(phi));
}
// one path, for one color c; returns the light it brings
float path(vec3 ro, vec3 rd, int c) {
    float beta = 1.0, st = SIGMA_S[c] + SIGMA_A[c], albedo = SIGMA_S[c] / st;
    for (int bounce = 0; bounce < 32; bounce++) {     // a path can reflect many times between neck and chest
        // outside: march to the marble
        float t = 0.0;
        bool hit = false;
        for (int i = 0; i < 256; i++) {
            float d = sdf(ro + t * rd);
            if (d < 1e-4) { hit = true; break; }
            t += d;
            if (t > 4.0) break;
        }
        if (!hit) return beta * studio(rd)[c];
        vec3 p = ro + t * rd, n = gradient(p);
        if (rnd() < fresnel(max(dot(n, -rd), 0.0), 1.0, ETA)) { rd = reflect(rd, n); ro = p + 2e-4 * n; continue; }
        if (OPAQUE) {                                 // a matte bounce, cosine-weighted, as in chapter 27
            float u1 = rnd(), a = 6.2831853 * rnd(), rr = sqrt(u1);
            vec3 tg = normalize(cross(n, abs(n.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
            rd = rr * cos(a) * tg + rr * sin(a) * cross(n, tg) + sqrt(1.0 - u1) * n;
            ro = p + 2e-4 * n; beta *= MATTE[c];
            continue;
        }
        // inside: refract in, then wander
        vec3 d = refract(rd, n, 1.0 / ETA);
        p -= 5e-4 * n;                                // half a millimeter in, safely inside
        bool escaped = false;
        for (int step = 0; step < 2000; step++) {
            float flight = -log(1.0 - rnd()) / st;
            // walk the flight, stopping at the surface if it comes first
            float s = 0.0;
            bool atSurface = false;
            // inside, smooth blends make the distance too large: step only a third of it, to be safe
            for (int i = 0; i < 160; i++) {
                float inside = -sdf(p + s * d);
                if (inside < 1e-4) { atSurface = true; break; }
                if (s + 0.3 * inside >= flight) { s = flight; break; }
                s += 0.3 * inside;
            }
            p += s * d;
            if (atSurface) {
                vec3 m = gradient(p);                 // outward
                if (rnd() < fresnel(max(dot(m, d), 0.0), ETA, 1.0)) { d = reflect(d, -m); p -= 5e-4 * m; continue; }
                rd = refract(d, -m, ETA); ro = p + 2e-4 * m; escaped = true; break;
            }
            if (rnd() > albedo) return 0.0;           // absorbed
            d = isotropic();
        }
        if (!escaped) return 0.0;
    }
    return 0.0;
}
void main(void) {
    seed = pcg(uint(gl_FragCoord.x) * 1973u + uint(gl_FragCoord.y) * 9277u + uint(texelFetch(prevFrame, ivec2(gl_FragCoord.xy), 0).a) * 26699u);
    vec2 q = (2.0 * (gl_FragCoord.xy + vec2(rnd(), rnd()) - 0.5) - resolution) / resolution.y;
    vec3 ro = vec3(0.62, 0.7, 1.15), target = vec3(0.0, 0.53, 0.0);
    vec3 f = normalize(target - ro), r = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u = cross(r, f);
    vec3 rd = normalize(3.4 * f + q.x * r + q.y * u);
    OPAQUE = gl_FragCoord.x < 0.5 * resolution.x;
    int c = min(int(rnd() * 3.0), 2);
    vec3 col = vec3(0.0);
    col[c] = 3.0 * path(ro, rd, c);
    vec4 o = accumulate(col, 8192);
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.0) o.rgb = vec3(1.0);
    fragColor = o;
}
