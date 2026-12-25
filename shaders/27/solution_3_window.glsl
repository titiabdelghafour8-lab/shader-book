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

// ---- The room: 4 m wide, 3 m high, 4 m deep; a lamp in the ceiling; three balls ----
const float PI = 3.14159265;
const vec3 ROOM = vec3(2.0, 3.0, 2.0);           // x and z from -2 to 2, y from 0 to 3
// the lamp: a rectangle in the ceiling, LAMP_HALF on each side of the middle, facing down
vec3 LE = vec3(17.0, 15.0, 12.0);                // its radiance: brighter if smaller (set in main)
vec2 LAMP_HALF = vec2(0.5, 0.5);
struct Material { vec3 color; float rough; bool metal; };
const int N_BALLS = 3;
vec4 balls[3] = vec4[3](vec4(-1.0, 0.6, -0.9, 0.6), vec4(0.1, 0.42, -0.15, 0.42), vec4(1.05, 0.7, -1.15, 0.7));
Material material(int id, vec3 p) {
    if (id == 0 && p.y < 1e-3) {                                                // the floor: planks
        float plank = floor(p.x * 5.0), shade = fract(sin(plank * 12.9898) * 43758.5453);
        return Material(vec3(0.55, 0.4, 0.27) * (0.8 + 0.35 * shade), 1.0, false);
    }
    if (id == 0) return Material(vec3(0.75), 1.0, false);                       // ceiling and walls
    if (id == 1) return Material(vec3(0.7, 0.12, 0.08), 1.0, false);            // left wall: red
    if (id == 2) return Material(vec3(0.12, 0.35, 0.65), 1.0, false);           // right wall: blue
    if (id == 3) return Material(vec3(0.8), 1.0, false);                        // ball 0: white matte
    if (id == 4) return Material(vec3(1.0, 0.78, 0.34), 0.25, true);            // ball 1: gold
    return Material(vec3(0.9), 0.05, true);                                     // ball 2: almost a mirror
}
struct Hit { float t; vec3 n; int id; bool lamp; };
// an opening in the left wall (challenge 3): rays that go through it see the sky, id -2
bool WINDOW = false;
const vec2 WIN_Y = vec2(1.0, 2.2), WIN_Z = vec2(-1.3, 0.1);
// the nearest surface along the ray: walls from the inside, balls from the outside, the lamp
Hit intersect(vec3 o, vec3 d) {
    Hit h; h.t = 1e30; h.id = -1; h.lamp = false;
    // walls: the ray leaves the box through one of them
    vec3 inv = 1.0 / d;
    vec3 tA = (vec3(-ROOM.x, 0.0, -ROOM.z) - o) * inv, tB = (vec3(ROOM.x, ROOM.y, ROOM.z) - o) * inv;
    vec3 tf = max(tA, tB);
    float t = min(min(tf.x, tf.y), tf.z);
    if (t > 1e-4) {
        h.t = t;
        if (t == tf.x) { h.n = vec3(-sign(d.x), 0.0, 0.0); h.id = d.x < 0.0 ? 1 : 2; }
        else if (t == tf.y) { h.n = vec3(0.0, -sign(d.y), 0.0); h.id = 0; }
        else { h.n = vec3(0.0, 0.0, -sign(d.z)); h.id = 0; }
        vec3 p = o + t * d;
        h.lamp = d.y > 0.0 && t == tf.y && abs(p.x) < LAMP_HALF.x && abs(p.z) < LAMP_HALF.y;
        if (WINDOW && h.id == 1 && p.y > WIN_Y.x && p.y < WIN_Y.y && p.z > WIN_Z.x && p.z < WIN_Z.y) h.id = -2;
    }
    for (int i = 0; i < N_BALLS; i++) {
        vec3 oc = o - balls[i].xyz;
        float b = dot(oc, d), c = dot(oc, oc) - balls[i].w * balls[i].w, disc = b * b - c;
        if (disc < 0.0) continue;
        float tb = -b - sqrt(disc);
        if (tb > 1e-4 && tb < h.t) { h.t = tb; h.n = (oc + tb * d) / balls[i].w; h.id = 3 + i; h.lamp = false; }
    }
    return h;
}
bool visible(vec3 a, vec3 b) {                    // nothing between a and b (a little short of b)
    vec3 d = b - a;
    float L = length(d);
    Hit h = intersect(a, d / L);
    return h.t > L - 1e-3;
}

// ---- Materials: matte (Lambert) or metal (GGX, chapter 24) ----
// f(l, v) cos(theta_l): what the surface sends toward v of light arriving from l
vec3 brdfCos(Material m, vec3 n, vec3 v, vec3 l) {
    float nl = dot(n, l), nv = dot(n, v);
    if (nl <= 0.0 || nv <= 0.0) return vec3(0.0);
    if (!m.metal) return m.color / PI * nl;
    float a = m.rough * m.rough;
    vec3 h = normalize(l + v);
    float nh = max(dot(n, h), 0.0), a2 = a * a;
    float D = a2 / (PI * pow(nh * nh * (a2 - 1.0) + 1.0, 2.0));
    float G = 2.0 * nl / (nl + sqrt(a2 + (1.0 - a2) * nl * nl)) * 2.0 * nv / (nv + sqrt(a2 + (1.0 - a2) * nv * nv));
    vec3 F = m.color + (1.0 - m.color) * pow(max(1.0 - dot(v, h), 0.0), 5.0);
    return D * G * F / (4.0 * nv);                // the cos(theta_l) cancels against the denominator's
}
// pick a direction l from v, with its density per solid angle
vec3 frame(vec3 n, vec3 local) {                  // local: z along n
    vec3 t = normalize(abs(n.y) < 0.99 ? cross(n, vec3(0.0, 1.0, 0.0)) : cross(n, vec3(1.0, 0.0, 0.0)));
    return local.x * t + local.y * cross(n, t) + local.z * n;
}
float pdfBrdf(Material m, vec3 n, vec3 v, vec3 l) {
    float nl = dot(n, l);
    if (nl <= 0.0) return 0.0;
    if (!m.metal) return nl / PI;                 // cosine-weighted
    float a = m.rough * m.rough, a2 = a * a;
    vec3 h = normalize(l + v);
    float nh = max(dot(n, h), 0.0);
    float D = a2 / (PI * pow(nh * nh * (a2 - 1.0) + 1.0, 2.0));
    return D * nh / (4.0 * max(dot(v, h), 1e-6)); // facets picked by D cos, turned into l's density
}
vec3 sampleBrdf(Material m, vec3 n, vec3 v) {
    float u1 = rnd(), u2 = rnd(), phi = 2.0 * PI * u2;
    if (!m.metal) {                               // cosine-weighted: a uniform disk, lifted
        float r = sqrt(u1);
        return frame(n, vec3(r * cos(phi), r * sin(phi), sqrt(max(1.0 - u1, 0.0))));
    }
    float a = m.rough * m.rough;
    float c2 = (1.0 - u1) / (1.0 + (a * a - 1.0) * u1);  // GGX: cos^2 of the facet's tilt (chapter 24)
    float s = sqrt(max(1.0 - c2, 0.0));
    vec3 h = frame(n, vec3(s * cos(phi), s * sin(phi), sqrt(c2)));
    return reflect(-v, h);
}
// a point on the lamp, uniform over its area; returns its density per unit area
vec3 sampleLamp(out float pdfArea) {
    pdfArea = 1.0 / (4.0 * LAMP_HALF.x * LAMP_HALF.y);
    return vec3((2.0 * rnd() - 1.0) * LAMP_HALF.x, ROOM.y, (2.0 * rnd() - 1.0) * LAMP_HALF.y);
}

// ---- The camera, and the running average ----
vec3 cameraRay(vec2 jitter, out vec3 ro) {
    vec2 q = (2.0 * (gl_FragCoord.xy + jitter - 0.5) - resolution) / resolution.y;
    ro = vec3(0.0, 1.45, 1.95);                  // just inside the front wall
    vec3 f = normalize(vec3(0.0, 1.05, -2.0) - ro), r = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u = cross(r, f);
    return normalize(1.3 * f + q.x * r + q.y * u);
}

// ---- One path ----
// LIGHT: at each bounce, also aim one shadow ray at a random point of the lamp (next event).
// HITS: count the lamp when a bounce happens to hit it. MIS: both, each weighted by the balance
// heuristic, so nothing is counted twice. ROULETTE: after the second bounce, keep a path with
// probability q, and divide what it carries by q. maxDepth: the most bounces.
const int LIGHT = 1, HITS = 2, MIS = 3;
int ONLY = -1;                                    // >= 0: keep only light that reflected exactly ONLY times
bool keep(int reflections) { return ONLY < 0 || reflections == ONLY; }
bool POWER = false;                               // MIS weights: the power heuristic instead of the balance
float misWeight(float a, float b) { return POWER ? a * a / (a * a + b * b) : a / (a + b); }
vec3 radiance(vec3 ro, vec3 rd, int mode, bool roulette, int maxDepth) {
    vec3 L = vec3(0.0), beta = vec3(1.0);
    float lastPdf = 0.0;                          // the density of the direction that brought us here
    for (int depth = 0; depth <= 64; depth++) {
        Hit h = intersect(ro, rd);
        if (h.id < 0) break;
        if (h.lamp) {
            if (!keep(depth)) break;
            if (depth == 0) L += LE;              // seen directly from the camera
            else if (mode == HITS) L += beta * LE;
            else if (mode == MIS) {
                float cosL = rd.y, pL = h.t * h.t / (cosL * 4.0 * LAMP_HALF.x * LAMP_HALF.y);
                L += beta * LE * misWeight(lastPdf, pL);
            }
            break;                                // the lamp reflects nothing
        }
        if (depth >= maxDepth) break;
        vec3 p = ro + h.t * rd, n = h.n, v = -rd;
        Material m = material(h.id, p);
        if (mode != HITS && keep(depth + 1)) {    // next event: a shadow ray to the lamp
            float pA;
            vec3 y = sampleLamp(pA);
            vec3 l = y - p;
            float dist = length(l);
            l /= dist;
            float cosL = l.y;                     // the lamp faces down
            if (cosL > 0.0 && dot(n, l) > 0.0 && visible(p + 1e-4 * n, y)) {
                float pL = pA * dist * dist / cosL;   // per unit area, turned into per solid angle
                float w = mode == MIS ? misWeight(pL, pdfBrdf(m, n, v, l)) : 1.0;
                L += beta * brdfCos(m, n, v, l) * LE / pL * w;
            }
        }
        vec3 l = sampleBrdf(m, n, v);
        float pdf = pdfBrdf(m, n, v, l);
        if (pdf <= 1e-8) break;
        beta *= brdfCos(m, n, v, l) / pdf;
        lastPdf = pdf;
        if (roulette && depth >= 2) {
            float q = min(max(beta.r, max(beta.g, beta.b)), 0.95);
            if (rnd() > q) break;
            beta /= q;
        }
        ro = p + 1e-4 * n; rd = l;
    }
    return L;
}

// Hard: no lamp; a window in the left wall, with the sky and the sun behind it. Three lights:
// the sky through the window (big, dim): shadow rays to a random point of the opening, and bounces
// that go out through it, combined by MIS. The sun (tiny, bright): a direction, not a place, so only
// shadow rays can find it: a bounce never hits a point. No MIS for it.
const vec3 SUN = vec3(-0.75, 0.6, 0.28);          // toward the sun (normalized in main)
const vec3 E_SUN = vec3(9.0, 8.2, 7.0);           // its light on a surface facing it
vec3 sky(vec3 d) { return mix(vec3(1.1, 1.1, 1.15), vec3(0.35, 0.55, 1.1), clamp(d.y, 0.0, 1.0)) * 1.6; }
float windowArea() { return (WIN_Y.y - WIN_Y.x) * (WIN_Z.y - WIN_Z.x); }

vec3 radianceWindow(vec3 ro, vec3 rd) {
    vec3 L = vec3(0.0), beta = vec3(1.0), sun = normalize(SUN);
    float lastPdf = 0.0;
    for (int depth = 0; depth <= 64; depth++) {
        Hit h = intersect(ro, rd);
        if (h.id == -2) {                               // out through the window: the sky
            float cosW = -rd.x, pW = h.t * h.t / (cosW * windowArea());
            L += beta * sky(rd) * (depth == 0 ? 1.0 : misWeight(lastPdf, pW));
            break;
        }
        if (h.id < 0) break;
        vec3 p = ro + h.t * rd, n = h.n, v = -rd;
        Material m = material(h.id, p);
        // the sky: a point of the opening
        vec3 y = vec3(-ROOM.x, mix(WIN_Y.x, WIN_Y.y, rnd()), mix(WIN_Z.x, WIN_Z.y, rnd()));
        vec3 l = y - p;
        float dist = length(l);
        l /= dist;
        float cosW = -l.x;                              // the opening faces the room: +x
        if (cosW > 0.0 && dot(n, l) > 0.0) {
            Hit s = intersect(p + 1e-4 * n, l);
            if (s.id == -2) {
                float pL = dist * dist / (cosW * windowArea());
                L += beta * brdfCos(m, n, v, l) * sky(l) / pL * misWeight(pL, pdfBrdf(m, n, v, l));
            }
        }
        // the sun: one direction; lit if a ray that way leaves through the opening
        if (dot(n, sun) > 0.0 && intersect(p + 1e-4 * n, sun).id == -2) L += beta * brdfCos(m, n, v, sun) * E_SUN;
        l = sampleBrdf(m, n, v);
        float pdf = pdfBrdf(m, n, v, l);
        if (pdf <= 1e-8) break;
        beta *= brdfCos(m, n, v, l) / pdf;
        lastPdf = pdf;
        if (depth >= 2) {
            float q = min(max(beta.r, max(beta.g, beta.b)), 0.95);
            if (rnd() > q) break;
            beta /= q;
        }
        ro = p + 1e-4 * n; rd = l;
    }
    return L;
}
void main(void) {
    WINDOW = true;
    LAMP_HALF = vec2(0.0);                              // the lamp is off
    seed = pcg(uint(gl_FragCoord.x) * 1973u + uint(gl_FragCoord.y) * 9277u + uint(texelFetch(prevFrame, ivec2(gl_FragCoord.xy), 0).a) * 26699u);
    vec3 ro, rd = cameraRay(vec2(rnd(), rnd()), ro);
    fragColor = accumulate(radianceWindow(ro, rd), 8192);
}
