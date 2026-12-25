#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;
vec3 tone(vec3 x) { return x / (1.0 + x); }      // keeps bright values below 1

// random numbers: a hash (PCG), stepped along a state that each pixel owns
uint pcg(uint v) {
    uint s = v * 747796405u + 2891336453u;
    uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
    return (w >> 22u) ^ w;
}
uint seed;
float rnd() { seed = pcg(seed); return float(seed >> 8u) / 16777216.0; }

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


// 64 small lamps, of many colors and strengths, and one shadow ray per pixel per frame, new every
// frame (no running average: this is what one frame gets). Left: the lamp is picked at random, each
// with probability 1/64. Right: resampled importance sampling: 16 lamps are picked at random, each
// is weighed by how much light it would bring if nothing were in the way, and one of them is kept,
// with probability proportional to its weight. The shadow ray goes to that one.
const int LIGHTS = 64;
float hash(int i, int k) { return float(pcg(uint(i) * 7u + uint(k) * 131u) >> 8u) / 16777216.0; }
vec3 lightPos(int i) {                            // along the walls, near the ceiling and the floor
    float a = hash(i, 1), b = hash(i, 2);
    int wall = i % 4;
    vec3 p = vec3(mix(-1.9, 1.9, a), mix(0.2, 2.8, b), -1.9);
    if (wall == 1) p = vec3(-1.9, p.y, mix(-1.9, 1.5, a));
    if (wall == 2) p = vec3(1.9, p.y, mix(-1.9, 1.5, a));
    if (wall == 3) p = vec3(mix(-1.9, 1.9, a), 2.9, mix(-1.9, 1.5, b));
    return p;
}
vec3 lightPower(int i) {                          // strengths over a factor 100
    vec3 tint = 0.5 + 0.5 * cos(6.2831853 * (hash(i, 3) + vec3(0.0, 0.33, 0.67)));
    return tint * 0.6 * pow(10.0, 2.0 * hash(i, 4));
}
// the light lamp i would bring to p if nothing were in the way: f cos E
vec3 unshadowed(int i, vec3 p, vec3 n, vec3 v, Material m) {
    vec3 l = lightPos(i) - p;
    float d2 = dot(l, l);
    l = normalize(l);
    return brdfCos(m, n, v, l) * lightPower(i) / (4.0 * PI * d2);
}
float lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
void main(void) {
    LAMP_HALF = vec2(0.0);                         // the ceiling lamp is off
    seed = pcg(uint(gl_FragCoord.x) * 1973u + uint(gl_FragCoord.y) * 9277u + uint(time * 60.0) * 26699u);
    vec3 ro, rd = cameraRay(vec2(0.5), ro);
    Hit h = intersect(ro, rd);
    vec3 col = vec3(0.0);
    if (h.id >= 0) {
        vec3 p = ro + h.t * rd, n = h.n, v = -rd;
        Material m = material(h.id, p);
        int pick; vec3 value;
        if (gl_FragCoord.x < 0.5 * resolution.x) {
            pick = min(int(rnd() * float(LIGHTS)), LIGHTS - 1);
            value = unshadowed(pick, p, n, v, m) * float(LIGHTS);          // divided by p = 1/64
        } else {
            // a reservoir: go through the candidates once, keeping each with probability w / (sum so far)
            float wsum = 0.0, chosen = 0.0;
            pick = 0;
            for (int k = 0; k < 16; k++) {
                int i = min(int(rnd() * float(LIGHTS)), LIGHTS - 1);
                float w = lum(unshadowed(i, p, n, v, m)) * float(LIGHTS);     // target / (1/64)
                wsum += w;
                if (w > 0.0 && rnd() * wsum < w) { pick = i; chosen = w / float(LIGHTS); }
            }
            value = chosen > 0.0 ? unshadowed(pick, p, n, v, m) / chosen * (wsum / 16.0) : vec3(0.0);
        }
        if (dot(value, value) > 0.0 && !visible(p + 1e-3 * n, lightPos(pick))) value = vec3(0.0);
        col = value;
    }
    col = pow(tone(col), vec3(1.0 / 2.2));
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.0) col = vec3(1.0);
    fragColor = vec4(col, 1.0);
}
