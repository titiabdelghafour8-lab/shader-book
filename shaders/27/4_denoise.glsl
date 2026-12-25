#version 150
uniform float time;
uniform vec2 resolution;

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

// The second pass: a denoiser. For each pixel, average the noisy pixels around it, but only those that
// show the same kind of surface: near the same point, facing the same way. The guides are exact: this
// pass traces the camera ray again, which costs one intersection per pixel. Light is divided by the
// surface's color before averaging and multiplied back after, so that textures and colors stay sharp.
// Metal balls are left alone: what they show is a reflection, which these guides don't describe.
// Left half: the noisy picture. Right half: denoised.
uniform sampler2D noisy;                          // the first pass, 4_noisy, as Previous Render Pass

struct Guide { vec3 p, n, albedo; bool lamp, mirror; };
Guide guide(vec2 pixel) {
    vec3 ro, rd;
    vec2 save = gl_FragCoord.xy;
    vec2 q = (2.0 * pixel - resolution) / resolution.y;    // the same ray as cameraRay(0.5) at that pixel
    ro = vec3(0.0, 1.45, 1.95);
    vec3 f = normalize(vec3(0.0, 1.05, -2.0) - ro), r = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u = cross(r, f);
    rd = normalize(1.3 * f + q.x * r + q.y * u);
    Hit h = intersect(ro, rd);
    Guide g;
    g.p = ro + h.t * rd; g.n = h.n; g.lamp = h.lamp;
    Material m = material(h.id, g.p);
    g.mirror = !h.lamp && m.metal;               // shows a reflection: the guides don't describe it
    g.albedo = h.lamp ? vec3(1.0) : max(m.color, vec3(0.05));
    return g;
}
void main(void) {
    ivec2 px = ivec2(gl_FragCoord.xy);
    vec3 raw = texelFetch(noisy, px, 0).rgb;
    vec3 col = raw;
    if (gl_FragCoord.x > 0.5 * resolution.x) {
        Guide c = guide(gl_FragCoord.xy);
        if (!c.lamp && !c.mirror) {
            vec3 sum = vec3(0.0);
            float wsum = 0.0;
            for (int j = -7; j <= 7; j++)
                for (int i = -7; i <= 7; i++) {
                    ivec2 o = px + ivec2(i, j);
                    if (o.x < 0 || o.y < 0 || o.x >= int(resolution.x) || o.y >= int(resolution.y)) continue;
                    Guide g = guide(vec2(o) + 0.5);
                    if (g.lamp || g.mirror) continue;
                    float w = exp(-dot(g.p - c.p, g.p - c.p) / (2.0 * 0.05 * 0.05))   // within about 5 cm
                            * pow(max(dot(g.n, c.n), 0.0), 64.0)                    // facing the same way
                            * exp(-float(i * i + j * j) / 40.0);                    // nearer pixels count more
                    // a rare, very bright sample would spread into a blotch: cap it (this darkens a little)
                    sum += w * min(texelFetch(noisy, o, 0).rgb, vec3(1.5)) / g.albedo;
                    wsum += w;
                }
            col = sum / wsum * c.albedo;
        }
    }
    col = pow(tone(col), vec3(1.0 / 2.2));
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.0) col = vec3(1.0);
    fragColor = vec4(col, 1.0);
}
