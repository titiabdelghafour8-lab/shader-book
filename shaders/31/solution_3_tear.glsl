#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;     // KodeLife's Previous Frame, at RGBA 32F: this shader's own last picture
out vec4 fragColor;

// The state of the world lives in a few pixels of the last picture, read exactly as written.
vec4 past(int i, int j) { return texelFetch(prevFrame, ivec2(i, j), 0); }
// Start again on the first frames, and whenever the picture was cleared (a resize, say): the top-right
// pixel keeps a mark, 7 in its alpha, that a cleared picture doesn't have.
bool starting() { return time < 0.1 || past(int(resolution.x) - 1, int(resolution.y) - 1).a != 7.0; }
vec4 marked(vec4 o) {                          // call last: puts the mark in the top-right pixel
    if (gl_FragCoord.x > resolution.x - 1.0 && gl_FragCoord.y > resolution.y - 1.0) o.a = 7.0;
    return o;
}
// shapes, antialiased over aa: 1 inside, 0 outside
float disk(vec2 p, vec2 c, float r, float aa) { return clamp((r - length(p - c)) / aa + 0.5, 0.0, 1.0); }
float segment(vec2 p, vec2 a, vec2 b) {        // distance from p to the segment ab
    vec2 pa = p - a, ba = b - a;
    return length(pa - ba * clamp(dot(pa, ba) / max(dot(ba, ba), 1e-12), 0.0, 1.0));
}
float line(float d, float w, float aa) { return clamp((w - d) / aa + 0.5, 0.0, 1.0); }

// Hard: the same flag in a storm. A spring stretched beyond TEAR times its length breaks, for good.
// Each particle keeps, in the 4th number of its position pixel, six bits: which of its springs (right,
// up, the two diagonals above, two to the right, two up) still hold. A triangle with a broken edge
// isn't drawn.
const float TEAR = 1.3;
const float CYCLE = 20.0;                  // a new flag every 20 seconds; pixel (N, 0) counts them
// The flag: 16 by 10 particles, held along the pole, pushed by gusts of wind. Springs join each
// particle to its neighbors: across and up (they hold the cloth together), on the diagonals (they keep
// it from shearing), and two apart (they resist bending). The wind pushes each particle along the
// cloth's normal, in proportion to how squarely the air, as the particle feels it, meets the cloth.
// Memory: particle (i, j) keeps its position in pixel (i + 16 j, 0) and its velocity in (i + 16 j, 1).
// As in 3_rope, each of these 320 pixels replays the whole flag, SUB steps per frame.
const int NX = 16, NY = 10, N = NX * NY;
const float SP = 0.08;                     // the spacing: a flag 1.2 m by 0.72 m
const float KS = 80000.0, KD = 20000.0, KB = 2000.0;   // across/up, diagonal and bending springs, per mass
const float DAMP = 1.5;                    // damping along springs, per second
const float AIR = 6.0;                     // how strongly the wind grips, per second
const int SUB = 8;

vec3 wind(float t) {                       // gusts: along +x, swelling and turning a little
    float gust = 6.0 + 1.5 * mod(t, CYCLE) + 2.5 * sin(0.9 * t) + 1.2 * sin(2.3 * t + 1.0);   // and rising
    return gust * normalize(vec3(1.0, 0.0, 0.25 * sin(0.4 * t)));
}
int id(int i, int j) { return i + NX * j; }
vec3 rest(int i, int j) { return vec3(float(i) * SP, float(j) * SP, 0.0); }   // the pole is at x = 0

vec3 springPull(vec3 xa, vec3 xb, vec3 va, vec3 vb, float L, float k) {   // on a, from b
    vec3 d = xb - xa;
    float len = length(d);
    vec3 u = d / max(len, 1e-6);
    return (k * (len - L) + DAMP * dot(vb - va, u)) * u;
}

void main(void) {
    ivec2 px = ivec2(gl_FragCoord.xy);
    bool start = starting() || past(N, 0).r != floor(time / CYCLE);
    if (px.y == 0 && px.x == N) { fragColor = vec4(floor(time / CYCLE), 0.0, 0.0, 1.0); return; }
    if (px.y < 2 && px.x < N) {
        vec3 x[N], v[N];
        int bits[N];
        for (int n = 0; n < N; n++) {
            x[n] = start ? rest(n % NX, n / NX) : past(n, 0).xyz;
            v[n] = start ? vec3(0.0) : past(n, 1).xyz;
            bits[n] = start ? 63 : int(past(n, 0).w);
        }
        float h = 1.0 / (60.0 * float(SUB));
        for (int k = 0; k < SUB; k++) {
            vec3 w = wind(time + float(k) * h);
            vec3 a[N];
            for (int n = 0; n < N; n++) a[n] = vec3(0.0, -9.8, 0.0);
            for (int j = 0; j < NY; j++) for (int i = 0; i < NX; i++) {
                int n = id(i, j);
                // each spring once: to the right, up, the two diagonals above, two to the right, two up
                for (int sp = 0; sp < 6; sp++) {
                    ivec2 o = sp == 0 ? ivec2(1, 0) : sp == 1 ? ivec2(0, 1) : sp == 2 ? ivec2(1, 1) : sp == 3 ? ivec2(-1, 1) : sp == 4 ? ivec2(2, 0) : ivec2(0, 2);
                    if ((bits[n] & (1 << sp)) == 0 || i + o.x < 0 || i + o.x >= NX || j + o.y >= NY) continue;
                    int m = id(i + o.x, j + o.y);
                    float L = SP * length(vec2(o)), k = sp < 2 ? KS : sp < 4 ? KD : KB;
                    if (length(x[m] - x[n]) > TEAR * L) { bits[n] &= ~(1 << sp); continue; }   // it breaks
                    vec3 f = springPull(x[n], x[m], v[n], v[m], L, k);
                    a[n] += f; a[m] -= f;
                }
                // the wind, along the normal (from the neighbors on each side)
                vec3 du = x[id(min(i + 1, NX - 1), j)] - x[id(max(i - 1, 0), j)];
                vec3 dv = x[id(i, min(j + 1, NY - 1))] - x[id(i, max(j - 1, 0))];
                vec3 cr = cross(du, dv);
                if (dot(cr, cr) > 1e-10) {                  // torn edges can leave no sensible normal
                    vec3 nrm = normalize(cr);
                    a[n] += AIR * dot(w - v[n], nrm) * nrm;
                }
            }
            for (int n = 0; n < N; n++) {
                if (n % NX == 0) continue;               // held by the pole
                v[n] += h * a[n];                        // velocity first,
                x[n] += h * v[n];                        // then position: symplectic Euler
            }
        }
        fragColor = px.y == 0 ? vec4(x[px.x], float(bits[px.x])) : vec4(v[px.x], 1.0);
        return;
    }

    // ---- the picture: rays against the cloth's triangles (chapter 25's test) ----
    vec2 q = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 ro = vec3(0.3, 0.2, 1.75), ta = vec3(0.6, 0.3, 0.0);
    vec3 f = normalize(ta - ro), r = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u = cross(r, f);
    vec3 rd = normalize(1.6 * f + q.x * r + q.y * u);
    vec3 col = mix(vec3(0.55, 0.68, 0.85), vec3(0.25, 0.42, 0.7), clamp(rd.y * 2.0 + 0.3, 0.0, 1.0));   // sky
    // the pole: a vertical cylinder at x = z = 0, radius 2 cm, from the ground up to 0.85 m
    float best = 1e9; vec3 nb = vec3(0.0); vec2 uvb = vec2(-1.0);
    int hi = 0, hj = 0, htri = 0; float hu = 0.0, hv = 0.0;
    {
        vec2 o = ro.xz, d = rd.xz;
        float A = dot(d, d), B = dot(o, d), Cc = dot(o, o) - 0.02 * 0.02, D = B * B - A * Cc;
        if (D > 0.0) {
            float t = (-B - sqrt(D)) / A;
            float y = ro.y + t * rd.y;
            if (t > 0.0 && y < 0.85 && y > -2.0) { best = t; nb = normalize(vec3(o + t * d, 0.0).xzy); uvb = vec2(-2.0); }
        }
    }
    vec3 P[N];
    int B[N];
    for (int n = 0; n < N; n++) { P[n] = past(n, 0).xyz; B[n] = int(past(n, 0).w); }
    for (int j = 0; j + 1 < NY; j++) for (int i = 0; i + 1 < NX; i++) {
        for (int tri = 0; tri < 2; tri++) {
            int a = id(i, j), b = tri == 0 ? id(i + 1, j) : id(i + 1, j + 1), c = tri == 0 ? id(i + 1, j + 1) : id(i, j + 1);
            bool whole = tri == 0 ? (B[a] & 1) != 0 && (B[a + 1] & 2) != 0 && (B[a] & 4) != 0
                                  : (B[a] & 4) != 0 && (B[a] & 2) != 0 && (B[a + NX] & 1) != 0;
            if (!whole) continue;
            vec3 e1 = P[b] - P[a], e2 = P[c] - P[a], pv = cross(rd, e2);
            float det = dot(e1, pv);
            if (abs(det) < 1e-9) continue;
            vec3 tv = ro - P[a];
            float bu = dot(tv, pv) / det;
            if (bu < 0.0 || bu > 1.0) continue;
            vec3 qv = cross(tv, e1);
            float bv = dot(rd, qv) / det;
            if (bv < 0.0 || bu + bv > 1.0) continue;
            float t = dot(e2, qv) / det;
            if (t > 0.0 && t < best) {
                best = t; nb = normalize(cross(e1, e2));
                hi = i; hj = j; htri = tri; hu = bu; hv = bv;
                vec2 ua = vec2(i, j), ub = tri == 0 ? vec2(i + 1, j) : vec2(i + 1, j + 1), uc = tri == 0 ? vec2(i + 1, j + 1) : vec2(i, j + 1);
                uvb = ((1.0 - bu - bv) * ua + bu * ub + bv * uc) / vec2(NX - 1, NY - 1);   // 0..1 on the flag
            }
        }
    }
    if (best < 1e8) {
        if (uvb.x > -1.5) {                              // smooth normals: the vertices' normals, blended
            ivec2 va = ivec2(hi, hj), vb = htri == 0 ? ivec2(hi + 1, hj) : ivec2(hi + 1, hj + 1), vc = htri == 0 ? ivec2(hi + 1, hj + 1) : ivec2(hi, hj + 1);
            vec3 s = vec3(0.0);
            for (int k = 0; k < 3; k++) {
                ivec2 c = k == 0 ? va : k == 1 ? vb : vc;
                vec3 du = P[id(min(c.x + 1, NX - 1), c.y)] - P[id(max(c.x - 1, 0), c.y)];
                vec3 dv = P[id(c.x, min(c.y + 1, NY - 1))] - P[id(c.x, max(c.y - 1, 0))];
                s += (k == 0 ? 1.0 - hu - hv : k == 1 ? hu : hv) * normalize(cross(du, dv));
            }
            nb = normalize(s);
        }
        if (dot(nb, rd) > 0.0) nb = -nb;                 // cloth has two sides
        vec3 L = normalize(vec3(0.4, 0.8, 0.6));
        vec3 base;
        if (uvb.x < -1.5) base = vec3(0.7);              // the pole
        else {
            // this book's flag: a white wave on dark blue, and an orange sun
            vec2 fu = uvb * vec2(1.2, 0.72);
            base = vec3(0.08, 0.16, 0.38);
            float wv = abs(fu.y - 0.36 - 0.1 * sin(fu.x * 7.0)) - 0.04;
            base = mix(base, vec3(0.95), clamp(0.5 - wv * 300.0, 0.0, 1.0));
            base = mix(base, vec3(1.0, 0.55, 0.15), clamp(0.5 - (length(fu - vec2(0.95, 0.56)) - 0.07) * 300.0, 0.0, 1.0));
        }
        float diff = max(dot(nb, L), 0.0);
        col = base * (0.25 + 0.85 * diff);
    }
    col = pow(col, vec3(1.0 / 2.2));
    fragColor = marked(vec4(col, 1.0));
}
