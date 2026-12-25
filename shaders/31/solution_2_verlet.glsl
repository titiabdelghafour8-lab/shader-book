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

// Medium: left, symplectic Euler, as in 2_phase. Right: velocity Verlet: half a kick, a drift, half
// a kick. Both keep the area; Verlet also keeps the shape closer to the true motion: the thin white
// curve, computed with 50 Verlet steps per frame (row 2 of the memory). Gray: the curves of constant energy, v^2 / 2 - cos x, that the true motion follows.
// The bar under each panel is the disk's area, divided by the area it started with; the tick is 1.
// Memory: pixel (i, 0) is state i on the left, (i, 1) on the right; pixel (256, 0 or 1), the area;
// pixel (257, 0), which 8-second round this is.
const int N = 256;
const float H = 0.12;                            // a large step, to see the difference
const float CYCLE = 8.0;                         // start again every 8 seconds
const vec2 CENTER = vec2(1.2, 0.6);
const float RADIUS = 0.4;
const vec2 VIEW = vec2(3.4, 2.4);               // the panels show -VIEW to VIEW

vec2 advance(vec2 s, bool verlet) {              // s = (x, v)
    if (!verlet) { float v = s.y - H * sin(s.x); return vec2(s.x + H * v, v); }
    float v = s.y - 0.5 * H * sin(s.x);          // half a kick
    float x = s.x + H * v;                       // a drift
    return vec2(x, v - 0.5 * H * sin(x));        // half a kick, with the new position
}
float area(int row) {                            // the shoelace formula, around the boundary
    float a = 0.0;
    for (int i = 0; i < N; i++) {
        vec2 p = past(i, row).xy, q = past((i + 1) % N, row).xy;
        a += p.x * q.y - q.x * p.y;
    }
    return 0.5 * a;
}

void main(void) {
    ivec2 px = ivec2(gl_FragCoord.xy);
    bool start = starting() || past(N + 1, 0).r != floor(time / CYCLE);
    if (px.y < 3 && px.x < N) {
        float th = 6.2831853 * float(px.x) / float(N);
        vec2 s = start ? CENTER + RADIUS * vec2(cos(th), sin(th)) : past(px.x, px.y).xy;
        if (px.y < 2) s = advance(s, px.y == 1);
        else for (int k = 0; k < 50; k++) {          // the true motion, near enough
            float v = s.y - 0.01 * H * sin(s.x);
            s.x += 0.02 * H * v;
            s.y = v - 0.01 * H * sin(s.x);
        }
        fragColor = vec4(s, 0.0, 1.0);
        return;
    }
    if (px.y < 2 && px.x == N) { fragColor = vec4(area(px.y), 0.0, 0.0, 1.0); return; }
    if (px.y == 0 && px.x == N + 1) { fragColor = vec4(floor(time / CYCLE), 0.0, 0.0, 1.0); return; }

    float w = 0.5 * resolution.x;
    bool right = gl_FragCoord.x > w;
    int row = right ? 1 : 0;
    vec2 q = (gl_FragCoord.xy - vec2(right ? w : 0.0, 0.0)) / vec2(w, resolution.y);   // 0..1 in the panel
    vec2 p = (2.0 * q - 1.0) * VIEW;
    float aa = 2.0 * VIEW.y / resolution.y;
    vec3 col = vec3(0.05, 0.055, 0.065);
    // energy curves, a line every 0.25 of energy: the line width uses the gradient of the energy
    float e = 0.5 * p.y * p.y - cos(p.x), g = length(vec2(sin(p.x), p.y)) + 1e-3;
    col += 0.1 * line(abs(fract(4.0 * e + 0.5) - 0.5) / (4.0 * g), 0.7 * aa, aa);
    col += 0.12 * line(abs(p.y), 0.5 * aa, aa) + 0.12 * line(abs(p.x), 0.5 * aa, aa);   // axes
    vec3 ink = right ? vec3(0.6, 1.0, 0.5) : vec3(0.35, 0.8, 1.0);
    if (!start) {
        // the boundary, and whether p is inside it (count the edges crossed by a ray to the right)
        float d = 1e9;
        bool inside = false;
        vec2 a = past(N - 1, row).xy;
        for (int i = 0; i < N; i++) {
            vec2 b = past(i, row).xy;
            d = min(d, segment(p, a, b));
            if ((a.y > p.y) != (b.y > p.y) && p.x < a.x + (p.y - a.y) * (b.x - a.x) / (b.y - a.y)) inside = !inside;
            a = b;
        }
        if (inside) col = mix(col, ink, 0.25);
        col = mix(col, ink, line(d, 1.2 * aa, aa));
        float dt = 1e9;
        vec2 ta = past(N - 1, 2).xy;
        for (int i = 0; i < N; i++) { vec2 tb = past(i, 2).xy; dt = min(dt, segment(p, ta, tb)); ta = tb; }
        col = mix(col, vec3(1.0), line(dt, 0.5 * aa, aa));
        // the area bar, at the bottom: its full width is 4 times the starting area
        float ratio = past(N, row).r / (3.14159265 * RADIUS * RADIUS);
        if (q.y > 0.03 && q.y < 0.06 && q.x > 0.05 && q.x < 0.95) {
            float x = (q.x - 0.05) / 0.9 * 4.0;
            col = x < ratio ? ink : vec3(0.15);
            if (abs(x - 1.0) < 0.01) col = vec3(1.0);
        }
    }
    if (abs(gl_FragCoord.x - w) < 1.0) col = vec3(0.4);
    fragColor = marked(vec4(col, 1.0));
}
