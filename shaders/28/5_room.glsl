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

// ---- A point light at the lamp, and its shadow map ----
// The shadow map looks down from the light with a square view 150 degrees wide: texel (s, t) of the
// map, in [0, 1]^2, is the direction (TAN * (2s - 1), -1, TAN * (2t - 1)) from the light.
const vec3 LIGHT = vec3(0.0, 2.95, 0.0);
const float TAN = 3.7320508;                      // tan 75 degrees
// the 1 x 1 m lamp shrunk to a point: it still faces down, so it sends L_e A cos(theta) per steradian
// at an angle theta from straight down (a flat glowing patch looks smaller from the side)
const vec3 INTENSITY = vec3(17.0, 15.0, 12.0);   // L_e times its area, 1 m^2
// the light arriving at p, on a surface facing the light: per unit area, before the surface's cosine
vec3 lightAt(vec3 p) { vec3 l = LIGHT - p; float d2 = dot(l, l); return INTENSITY * max(l.y, 0.0) / sqrt(d2) / d2; }
vec3 mapDir(vec2 st) { return normalize(vec3(TAN * (2.0 * st.x - 1.0), -1.0, TAN * (2.0 * st.y - 1.0))); }
// where a point lands in the map, and its distance to the light; false if outside the view
bool toMap(vec3 p, out vec2 st, out float dist) {
    vec3 d = p - LIGHT;
    dist = length(d);
    if (d.y > -1e-3) return false;
    st = 0.5 + 0.5 * vec2(d.x, d.z) / (-d.y * TAN);
    return all(greaterThanEqual(st, vec2(0.0))) && all(lessThanEqual(st, vec2(1.0)));
}

// ---- Spherical harmonics: 9 functions on the sphere (bands 0, 1, 2) ----
// the real spherical harmonics up to band 2, at a unit direction d
void shBasis(vec3 d, out float Y[9]) {
    Y[0] = 0.282095;
    Y[1] = 0.488603 * d.y; Y[2] = 0.488603 * d.z; Y[3] = 0.488603 * d.x;
    Y[4] = 1.092548 * d.x * d.y; Y[5] = 1.092548 * d.y * d.z; Y[6] = 0.315392 * (3.0 * d.z * d.z - 1.0);
    Y[7] = 1.092548 * d.x * d.z; Y[8] = 0.546274 * (d.x * d.x - d.y * d.y);
}
// irradiance at a surface facing n, from the 9 coefficients: each band is weighted by the clamped
// cosine's own band: pi, 2 pi / 3, pi / 4 (Ramamoorthi and Hanrahan)
vec3 shIrradiance(vec3 c[9], vec3 n) {
    float Y[9];
    shBasis(n, Y);
    const float A[9] = float[9](3.141593, 2.094395, 2.094395, 2.094395, 0.785398, 0.785398, 0.785398, 0.785398, 0.785398);
    vec3 e = vec3(0.0);
    for (int k = 0; k < 9; k++) e += A[k] * c[k] * Y[k];
    return max(e, vec3(0.0));
}
// N directions spread evenly over the sphere: the Fibonacci spiral
vec3 fibonacci(int i, int N) {
    float z = 1.0 - (2.0 * float(i) + 1.0) / float(N);
    float phi = 2.399963 * float(i);               // the golden angle
    float r = sqrt(max(1.0 - z * z, 0.0));
    return vec3(r * cos(phi), r * sin(phi), z);
}

// ---- Light probes: 18 points of the room, 3 x 2 x 3, each holding 9 colors: the light arriving
// at it from every direction, as spherical harmonics. Texel (k, j) of the probes pass is color k of
// probe j. ----
const ivec3 GRID = ivec3(3, 2, 3);
const vec3 GRID_LO = vec3(-1.33, 0.75, -1.33), GRID_STEP = vec3(1.33, 1.5, 1.33);
vec3 probePos(int j) {
    ivec3 g = ivec3(j % 3, (j / 3) % 2, j / 6);
    vec3 p = GRID_LO + vec3(g) * GRID_STEP;
    // a probe inside a ball would see only the inside of the ball: move it out, just past the surface
    for (int i = 0; i < 3; i++) {
        vec3 d = p - balls[i].xyz;
        if (length(d) < balls[i].w + 0.05) p = balls[i].xyz + normalize(d) * (balls[i].w + 0.05);
    }
    return p;
}

// the 9 colors at any point: blend the 8 probes around it (trilinear interpolation)
void probeAt(sampler2D probes, vec3 p, out vec3 c[9]) {
    vec3 g = clamp((p - GRID_LO) / GRID_STEP, vec3(0.0), vec3(GRID - 1) - 1e-4);
    ivec3 i0 = ivec3(floor(g));
    vec3 f = g - vec3(i0);
    for (int k = 0; k < 9; k++) c[k] = vec3(0.0);
    for (int corner = 0; corner < 8; corner++) {
        ivec3 o = ivec3(corner & 1, (corner >> 1) & 1, corner >> 2);
        ivec3 gi = min(i0 + o, GRID - 1);
        float w = (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y) * (o.z == 1 ? f.z : 1.0 - f.z);
        int j = gi.x + 3 * gi.y + 6 * gi.z;
        for (int k = 0; k < 9; k++) c[k] += w * texelFetch(probes, ivec2(k, j), 0).rgb;
    }
}
// the radiance arriving from direction d, from the 9 colors (blurry: only low frequencies)
vec3 shRadiance(vec3 c[9], vec3 d) {
    float Y[9];
    shBasis(d, Y);
    vec3 r = vec3(0.0);
    for (int k = 0; k < 9; k++) r += c[k] * Y[k];
    return max(r, vec3(0.0));
}


// The finale: chapter 27's room, with what a game can afford every frame.
//   direct light: the point light, shadows from the shadow map, filtered (2_shadows);
//   bounce light: the 18 probes, blended (3_probes), for the matte surfaces and the gold;
//   the mirror ball: one ray, reflected, shaded the same way where it lands.
// No noise and no running average: every frame is complete.
uniform sampler2D shadowMap;                      // pass 2_depth
uniform sampler2D probes;                         // pass 3_probes
float shadow(vec3 p, vec3 n) {
    vec2 st; float dist;
    if (!toMap(p, st, dist)) return 1.0;             // outside the map's view: nothing to block it
    vec2 size = vec2(textureSize(shadowMap, 0));
    float bias = 0.03 + 0.08 * (1.0 - abs(dot(n, normalize(LIGHT - p))));
    float s = 0.0;
    for (int j = -2; j <= 2; j++)
        for (int i = -2; i <= 2; i++) {
            ivec2 t = clamp(ivec2(st * size) + ivec2(i, j), ivec2(0), ivec2(size) - 1);
            s += texelFetch(shadowMap, t, 0).r + bias >= dist ? 1.0 : 0.0;
        }
    return s / 25.0;
}
// what a surface sends toward v: direct from the light, plus the probes' bounce light
vec3 shade(vec3 p, vec3 n, vec3 v, int id) {
    Material m = material(id, p);
    vec3 l = normalize(LIGHT - p);
    vec3 E = lightAt(p) * shadow(p, n);
    vec3 c[9];
    probeAt(probes, p, c);
    vec3 indirect;
    if (!m.metal) indirect = m.color / PI * shIrradiance(c, n);
    else {                                         // rough metal: the probes' light from the mirror direction
        vec3 r = reflect(-v, n);
        vec3 F = m.color + (1.0 - m.color) * pow(max(1.0 - dot(n, v), 0.0), 5.0);
        indirect = F * shRadiance(c, r);
    }
    return brdfCos(m, n, v, l) * E + indirect;
}
void main(void) {
    vec3 ro, rd = cameraRay(vec2(0.5), ro);
    Hit h = intersect(ro, rd);
    vec3 col = vec3(0.0);
    if (h.lamp) col = LE;
    else if (h.id >= 0) {
        vec3 p = ro + h.t * rd;
        Material m = material(h.id, p);
        if (m.metal && m.rough < 0.1) {            // the mirror: follow one reflected ray
            vec3 r = reflect(rd, h.n);
            vec3 F = m.color + (1.0 - m.color) * pow(max(1.0 + dot(h.n, rd), 0.0), 5.0);
            Hit h2 = intersect(p + 1e-3 * h.n, r);
            vec3 seen = h2.lamp ? LE : h2.id >= 0 ? shade(p + h2.t * r, h2.n, -r, h2.id) : vec3(0.0);
            col = F * seen;
        } else col = shade(p, h.n, -rd, h.id);
    }
    fragColor = vec4(pow(tone(col), vec3(1.0 / 2.2)), 1.0);
}
