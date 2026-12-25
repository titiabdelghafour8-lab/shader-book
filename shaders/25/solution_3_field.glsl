#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// ---- The model: two pictures written by runner/bvh.py ----
uniform sampler2D nodes;          // bunny_nodes.png: 6 pixels per node
uniform sampler2D tris;           // bunny_tris.png: 9 pixels per triangle
// printed by bvh.py: the box around the model
const vec3 MODEL_MIN = vec3(-0.094690, 0.032987, -0.061874), MODEL_SIZE = vec3(0.155699, 0.154334, 0.120674);

bool flipN, flipT;                // set once, in main, by findOrientation()
bool magenta(vec3 c) { return c.r > 0.9 && c.g < 0.1 && c.b > 0.9; }
void findOrientation() {          // the file's last row is magenta: is it at the top or at the bottom?
    flipN = magenta(texelFetch(nodes, ivec2(0, 0), 0).rgb);
    flipT = magenta(texelFetch(tris, ivec2(0, 0), 0).rgb);
}
// the three bytes of pixel k of a picture, counting n pixels to a row, rows in the order of the file
ivec3 bytes(sampler2D s, bool flip, int k, int n) {
    int row = k / n, col = k - row * n;
    if (flip) row = textureSize(s, 0).y - 1 - row;
    return ivec3(round(texelFetch(s, ivec2(col, row), 0).rgb * 255.0));
}
float value(ivec3 b) { return float(b.x * 256 + b.y); }   // a 16-bit number: red is the high byte

struct Node { vec3 lo, hi; int number, count; };
Node node(int i) {
    int n = textureSize(nodes, 0).x / 6 * 6;                // pixels used in a row: whole nodes only
    int k = i * 6;
    ivec3 a = bytes(nodes, flipN, k, n);
    ivec3 b = bytes(nodes, flipN, k + 1, n);
    ivec3 c = bytes(nodes, flipN, k + 2, n);
    ivec3 d = bytes(nodes, flipN, k + 3, n);
    ivec3 e = bytes(nodes, flipN, k + 4, n);
    ivec3 f = bytes(nodes, flipN, k + 5, n);
    Node nd;
    nd.lo = vec3(value(a), value(b), value(c));
    nd.hi = vec3(value(d), value(e), value(f));
    nd.number = a.z * 65536 + b.z * 256 + c.z;               // 24 bits, in the blue of pixels 0 to 2
    nd.count = d.z;                                         // 0: an inner node
    return nd;
}
vec3 corner(int i, int j) {                                 // corner j of triangle i
    int n = textureSize(tris, 0).x / 9 * 9;
    int k = i * 9 + j * 3;
    return vec3(value(bytes(tris, flipT, k, n)), value(bytes(tris, flipT, k + 1, n)), value(bytes(tris, flipT, k + 2, n)));
}

// Moller and Trumbore: solve o + t d = p0 + u e1 + v e2 by Cramer's rule
bool hitTriangle(vec3 o, vec3 d, vec3 p0, vec3 p1, vec3 p2, inout float best, out vec3 normal, out vec2 uv) {
    vec3 e1 = p1 - p0, e2 = p2 - p0, p = cross(d, e2);
    float det = dot(e1, p);                                 // = -det(d, e1, e2): zero when the ray is parallel to the triangle
    if (abs(det) < 1e-9) return false;
    float inv = 1.0 / det;
    vec3 s = o - p0;
    float u = dot(s, p) * inv;
    if (u < 0.0 || u > 1.0) return false;
    vec3 q = cross(s, e1);
    float v = dot(d, q) * inv;
    if (v < 0.0 || u + v > 1.0) return false;
    float t = dot(e2, q) * inv;
    if (t <= 0.0 || t >= best) return false;
    best = t; normal = cross(e1, e2); uv = vec2(u, v);
    return true;
}
// the slab test: the ray is inside the box between the last entry and the first exit
vec2 hitBox(vec3 o, vec3 invD, vec3 lo, vec3 hi) {
    vec3 t1 = (lo - o) * invD, t2 = (hi - o) * invD;
    vec3 tn = min(t1, t2), tf = max(t1, t2);
    return vec2(max(max(tn.x, tn.y), max(tn.z, 0.0)), min(min(tf.x, tf.y), tf.z));
}

struct Hit { float t; vec3 normal; vec2 uv; int triangle, boxes, tests; };
// Walk the tree from the root. At an inner node, go into the nearer child the ray crosses and keep
// the other on a stack; at a leaf, test its triangles. A box that starts beyond the best hit so far
// is skipped with everything inside it. Distances are in the model's units, 0 to 65535.
// anyHit: stop at the first triangle found (enough for a shadow). Hits beyond tMax don't count.
Hit trace(vec3 o, vec3 d, bool anyHit, float tMax) {
    Hit h; h.t = tMax; h.triangle = -1; h.boxes = 0; h.tests = 0;
    vec3 invD = 1.0 / d;
    int stack[32]; int sp = 0;
    Node root = node(0);
    vec2 r = hitBox(o, invD, root.lo, root.hi);
    int i = r.x <= r.y && r.x < h.t ? 0 : -1;
    while (i >= 0) {
        Node n = node(i); h.boxes++;
        int next = -1;
        if (n.count > 0) {                                  // a leaf: test its triangles
            for (int k = 0; k < n.count; k++) {
                int j = n.number + k;
                h.tests++;
                vec3 nj; vec2 uvj;                         // out arguments: written back even on a miss
                if (hitTriangle(o, d, corner(j, 0), corner(j, 1), corner(j, 2), h.t, nj, uvj)) {
                    h.triangle = j; h.normal = nj; h.uv = uvj;
                }
            }
            if (anyHit && h.triangle >= 0) break;
        } else {                                            // inner: its children are i + 1 and n.number
            Node a = node(i + 1), b = node(n.number);
            vec2 ra = hitBox(o, invD, a.lo, a.hi), rb = hitBox(o, invD, b.lo, b.hi);
            bool ha = ra.x <= ra.y && ra.x < h.t, hb = rb.x <= rb.y && rb.x < h.t;
            if (ha && hb) {
                bool aFirst = ra.x <= rb.x;
                next = aFirst ? i + 1 : n.number;
                if (sp < 32) stack[sp++] = aFirst ? n.number : i + 1;
            } else if (ha) next = i + 1;
            else if (hb) next = n.number;
        }
        while (next < 0 && sp > 0) {                        // back up: the next box waiting, if still nearer
            int j = stack[--sp];
            Node m = node(j);
            vec2 rm = hitBox(o, invD, m.lo, m.hi);
            if (rm.x <= rm.y && rm.x < h.t) next = j;
        }
        i = next;
    }
    return h;
}
// a ray in the world, in the model's units: the same stretch for the start and the direction,
// so the distance t along it is the same number in both
Hit traceWorld(vec3 ro, vec3 rd, bool anyHit) {
    vec3 s = 65535.0 / MODEL_SIZE;
    Hit h = trace((ro - MODEL_MIN) * s, rd * s, anyHit, 1e30);
    h.normal = normalize(h.normal * s);                    // normals go by the inverse transpose of the stretch 1/s: times s
    return h;
}

// Hard: 25 bunnies, one model. Each bunny is an instance: a position, a turn and a size. Instead of
// moving the model, move the ray into each bunny's own space and trace the one tree there; the
// distance t along the ray is the same number in both spaces, so the nearest hit over all bunnies
// is simply the smallest t. Ray tracing hardware does exactly this, with a second tree over the
// instances; here 25 boxes are few enough to test one by one.
const int N = 5;
struct Instance { vec3 pos; float turn, size; };
Instance instance(int k) {
    int i = k % N, j = k / N;
    float rnd = fract(sin(float(k) * 12.9898) * 43758.5453);
    Instance b;
    b.size = 0.6 + 0.8 * rnd;
    b.pos = vec3(0.25 * float(i - N / 2), 0.0, -0.25 * float(j - N / 2));
    b.turn = 6.2831853 * fract(rnd * 7.13) + time * (0.2 + 0.3 * rnd) * (k % 2 == 0 ? 1.0 : -1.0);
    return b;
}
// world to the instance's space: subtract the position, turn back about y, divide by the size;
// the model stands on its lowest point, at the middle of its box
vec3 toLocal(Instance b, vec3 p, float w) {
    float c = cos(b.turn), s = sin(b.turn);
    p -= w * b.pos;
    p = vec3(c * p.x - s * p.z, p.y, s * p.x + c * p.z) / b.size;
    return p + w * vec3(MODEL_MIN.x + 0.5 * MODEL_SIZE.x, MODEL_MIN.y, MODEL_MIN.z + 0.5 * MODEL_SIZE.z);
}
vec3 toWorld(Instance b, vec3 n) {                          // a normal: only the turn matters
    float c = cos(b.turn), s = sin(b.turn);
    return vec3(c * n.x + s * n.z, n.y, -s * n.x + c * n.z);
}
Hit traceAll(vec3 ro, vec3 rd, bool anyHit, out int which) {
    vec3 s = 65535.0 / MODEL_SIZE;
    Hit best; best.t = 1e30; best.triangle = -1; which = -1;
    for (int k = 0; k < N * N; k++) {
        Instance b = instance(k);
        vec3 o = (toLocal(b, ro, 1.0) - MODEL_MIN) * s, d = toLocal(b, rd, 0.0) * s;
        Hit h = trace(o, d, anyHit, best.t);                // only nearer than what we have
        if (h.triangle >= 0) {
            best = h; which = k;
            best.normal = normalize(toWorld(b, normalize(h.normal * s)));
            if (anyHit) break;
        }
    }
    return best;
}
void main(void) {
    findOrientation();
    vec2 q = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 ro = vec3(1.25 * sin(0.1 * time), 0.75, 1.25 * cos(0.1 * time));
    vec3 f = normalize(vec3(0.0, 0.04, 0.0) - ro), r = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u = cross(r, f);
    vec3 rd = normalize(2.0 * f + q.x * r + q.y * u);
    vec3 sun = normalize(vec3(0.48, 0.75, 0.45));
    int k;
    Hit h = traceAll(ro, rd, false, k);
    float tFloor = rd.y < 0.0 ? -ro.y / rd.y : 1e30;
    vec3 col = mix(vec3(0.78, 0.84, 0.9), vec3(0.32, 0.5, 0.82), clamp(rd.y * 1.5, 0.0, 1.0));
    if (h.triangle >= 0 && h.t < tFloor) {
        vec3 p = ro + h.t * rd, n = dot(h.normal, rd) > 0.0 ? -h.normal : h.normal;
        int k2;
        float lit = max(dot(n, sun), 0.0) * (traceAll(p + 1e-4 * n, sun, true, k2).triangle >= 0 ? 0.0 : 1.0);
        vec3 albedo = 0.55 + 0.4 * cos(6.2831853 * (float(k) / float(N * N) + vec3(0.0, 0.33, 0.67)));
        col = albedo * (vec3(0.18, 0.2, 0.25) * (0.6 + 0.4 * n.y) + vec3(1.0, 0.95, 0.85) * lit);
    } else if (tFloor < 1e29) {
        vec3 p = ro + tFloor * rd;
        int k2;
        float lit = traceAll(p + vec3(0.0, 1e-4, 0.0), sun, true, k2).triangle >= 0 ? 0.0 : 1.0;
        col = vec3(0.75) * (vec3(0.2, 0.22, 0.27) + vec3(1.0, 0.95, 0.85) * sun.y * lit);
        col = mix(col, mix(vec3(0.78, 0.84, 0.9), vec3(0.32, 0.5, 0.82), 0.0), 1.0 - exp(-0.8 * tFloor));
    }
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
