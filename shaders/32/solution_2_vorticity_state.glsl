#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// ---- The grid: one cell per pixel of the state pass ----
// read cell c exactly; outside the picture, the nearest edge cell
vec4 cell(sampler2D s, ivec2 c) { return texelFetch(s, clamp(c, ivec2(0), ivec2(resolution) - 1), 0); }
// read at any point p, in cells, blending the four nearest cells (bilinear): we do it ourselves, so it
// doesn't depend on the texture's filter settings
vec4 at(sampler2D s, vec2 p) {
    p -= 0.5;
    ivec2 i = ivec2(floor(p));
    vec2 f = p - floor(p);
    return mix(mix(cell(s, i), cell(s, i + ivec2(1, 0)), f.x),
               mix(cell(s, i + ivec2(0, 1)), cell(s, i + ivec2(1, 1)), f.x), f.y);
}

// ---- Smoke: what the state pass keeps ----
// The fluid's velocity and pressure live on a coarse grid of cells, SCALE by SCALE pixels each, packed in
// the bottom-left corner of the state picture: cell g is pixel g, with (x, y) its velocity before the
// push is taken out (picture heights per second) and w its pressure p. The smoke's density lives in z,
// at every pixel, full size. A coarse grid needs fewer rounds of Jacobi for the push to reach across.
const int SCALE = 8;
const float DT = 1.0 / 60.0;
ivec2 NG() { return ivec2(resolution) / SCALE; }
float H() { return float(SCALE) / resolution.y; }  // a cell's size, in picture heights
vec4 g(sampler2D s, ivec2 i) { return texelFetch(s, clamp(i, ivec2(0), NG() - 1), 0); }
bool wall(ivec2 i) { return i.x <= 0 || i.y <= 0 || i.x >= NG().x - 1 || i.y >= NG().y - 1; }
vec2 moving(sampler2D s, ivec2 i) {              // the velocity, with the push taken out; 0 at the walls
    if (wall(i)) return vec2(0.0);
    vec2 slope = vec2(g(s, i + ivec2(1, 0)).w - g(s, i - ivec2(1, 0)).w,
                      g(s, i + ivec2(0, 1)).w - g(s, i - ivec2(0, 1)).w) / (2.0 * H());
    return g(s, i).xy - slope;
}
vec2 movingAt(sampler2D s, vec2 q) {            // q in cells (centers at i + 0.5): bilinear between cells
    q -= 0.5;
    ivec2 i = ivec2(floor(q));
    vec2 f = q - floor(q);
    return mix(mix(moving(s, i), moving(s, i + ivec2(1, 0)), f.x),
               mix(moving(s, i + ivec2(0, 1)), moving(s, i + ivec2(1, 1)), f.x), f.y);
}
uniform sampler2D state;         // KodeLife: a Previous Render Pass parameter pointed at this same pass
uniform vec4 mouse;              // KodeLife: Mouse Simple, "Drag + Start", in pixels

// Medium: vorticity confinement (Fedkiw, Stam and Jensen), in the right half only. Each cell measures
// the curl around it, omega, and finds which way |omega| grows: N. A small force EPS h (N x omega)
// pushes fluid around the strongest swirls, putting back the spin that blurring took away. Each frame:
// 1. each cell finds where its fluid was a moment ago, and takes the velocity from there (advection);
//    each pixel does the same for the smoke;
// 2. forces: smoke is warm and rises; a spoon (your mouse, or a moving one) pushes and adds smoke;
//    a candle at the bottom adds smoke;
// 3. each cell does a few rounds of Jacobi for the pressure p, starting from the last frame's p: the
//    average of its 4 neighbors, minus h^2 / 4 times the divergence. Over the frames, p keeps up.
const float BUOY = 1.5;          // how fast dense smoke accelerates upward, picture heights per second^2
const float FADE = 0.998;        // smoke left after a frame
const float SPOON = 0.04;        // the spoon's size, picture heights

vec2 spoon(out vec2 v) {         // the spoon's place, and its velocity v
    if (mouse.z > 0.0) {         // you drag: it pushes from where the drag began, toward the mouse
        vec2 d = (mouse.xy - mouse.zw) / resolution.y;
        v = length(d) > 1e-3 ? 0.8 * normalize(d) : vec2(0.0);
        return mouse.xy / resolution.y;
    }
    float a = 0.6 * time, R = 0.5 * resolution.x / resolution.y;     // a slow figure eight
    v = vec2(0.6 * R * 0.6 * cos(a), 0.2 * 1.2 * cos(2.0 * a));
    return vec2(R + 0.6 * R * sin(a), 0.5 + 0.2 * sin(2.0 * a));
}
float source(vec2 p) {           // where smoke is added, per second
    vec2 v, s = spoon(v), candle = vec2(0.5 * resolution.x / resolution.y, 0.05);
    return 4.0 * exp(-dot(p - s, p - s) / (SPOON * SPOON)) + 8.0 * exp(-dot(p - candle, p - candle) / 0.0006);
}

const float EPS = 3.0;
float curl(ivec2 i) {
    return (moving(state, i + ivec2(1, 0)).y - moving(state, i - ivec2(1, 0)).y
          - moving(state, i + ivec2(0, 1)).x + moving(state, i - ivec2(0, 1)).x) / (2.0 * H());
}
vec2 confinement(ivec2 i) {
    float w = curl(i);
    vec2 grad = vec2(abs(curl(i + ivec2(1, 0))) - abs(curl(i - ivec2(1, 0))), abs(curl(i + ivec2(0, 1))) - abs(curl(i - ivec2(0, 1))));
    if (length(grad) < 1e-5) return vec2(0.0);
    vec2 N = normalize(grad);
    return EPS * H() * vec2(N.y * w, -N.x * w);          // N x omega, with omega along z
}
// Pressure: ROUNDS rounds of Jacobi per frame, from the last frame's p. A cell can't see its neighbors'
// new values, so it computes them itself: round 1 on the cells up to ROUNDS - 1 away, round 2 up to
// ROUNDS - 2 away, ..., and the last round on itself alone. (A missing neighbor beyond a wall counts as
// the cell itself: p's slope across a wall is 0.)
const int ROUNDS = 4, SIDE = 2 * ROUNDS + 1;
float divergence(ivec2 i) {
    return (g(state, i + ivec2(1, 0)).x - g(state, i - ivec2(1, 0)).x + g(state, i + ivec2(0, 1)).y - g(state, i - ivec2(0, 1)).y) / (2.0 * H());
}
float pressure(ivec2 c) {
    float P[SIDE * SIDE], Q[SIDE * SIDE];
    for (int y = 0; y < SIDE; y++) for (int x = 0; x < SIDE; x++) P[y * SIDE + x] = g(state, c + ivec2(x, y) - ROUNDS).w;
    for (int r = ROUNDS - 1; r >= 0; r--) {                      // after this round, cells up to r away are new
        for (int y = ROUNDS - r; y <= ROUNDS + r; y++) for (int x = ROUNDS - r; x <= ROUNDS + r; x++) {
            ivec2 i = c + ivec2(x, y) - ROUNDS;
            float me = P[y * SIDE + x], sum = 0.0;
            sum += i.x + 1 < NG().x ? P[y * SIDE + x + 1] : me;
            sum += i.x - 1 >= 0 ? P[y * SIDE + x - 1] : me;
            sum += i.y + 1 < NG().y ? P[(y + 1) * SIDE + x] : me;
            sum += i.y - 1 >= 0 ? P[(y - 1) * SIDE + x] : me;
            Q[y * SIDE + x] = 0.25 * (sum - H() * H() * divergence(i));
        }
        for (int y = ROUNDS - r; y <= ROUNDS + r; y++) for (int x = ROUNDS - r; x <= ROUNDS + r; x++) P[y * SIDE + x] = Q[y * SIDE + x];
    }
    return P[ROUNDS * SIDE + ROUNDS];
}

void main(void) {
    ivec2 c = ivec2(gl_FragCoord.xy);
    if (time < 0.1) { fragColor = vec4(0.0); return; }
    float hp = 1.0 / resolution.y;                                   // a pixel, in picture heights
    vec2 p = gl_FragCoord.xy * hp;
    // the smoke, at this pixel: one step back along the flow (the velocity read from the grid)
    vec2 back = gl_FragCoord.xy - DT * movingAt(state, gl_FragCoord.xy / float(SCALE)) / hp;
    float smoke = min(FADE * at(state, back).z + DT * source(p), 3.0);
    vec4 o = vec4(0.0, 0.0, smoke, 0.0);
    if (all(lessThan(c, NG()))) {                                    // this pixel is also a cell of the grid
        vec2 x = (vec2(c) + 0.5) * H();                              // the cell's center
        vec2 backc = vec2(c) + 0.5 - DT * moving(state, c) / H();
        vec2 u = movingAt(state, backc);
        // forces: the smoke around the cell rises; the spoon pushes
        float dense = at(state, (vec2(c) + 0.5) * float(SCALE)).z;
        u.y += DT * BUOY * dense;
        vec2 sv, sp = spoon(sv);
        float w = exp(-dot(x - sp, x - sp) / (SPOON * SPOON));
        u = mix(u, sv, 0.25 * w);
        if (c.x > NG().x / 2 && !wall(c)) u += DT * confinement(c);
        o.xyw = vec3(u, pressure(c));
    }
    fragColor = o;
}
