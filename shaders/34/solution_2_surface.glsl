#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// ---- The scene: a small still life, drawn by ray marching (chapter 18) ----
// A ground, a ball, a ring standing up, a rounded box and a cone. Every style in this chapter draws
// these same shapes; only what it does with the light, the normal and the depth changes.
float sdBox(vec3 p, vec3 b, float r) { vec3 q = abs(p) - b; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r; }
float sdTorus(vec3 p, vec2 t) { return length(vec2(length(p.xz) - t.x, p.y)) - t.y; }
float sdCone(vec3 p, float h, float r) {                  // a cone with its tip at the top, base radius r at y = 0
    vec2 q = vec2(length(p.xz), p.y), a = vec2(r, 0.0), b = vec2(0.0, h);
    vec2 e = b - a, w = q - a;
    vec2 d1 = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0), d2 = vec2(q.x - min(q.x, r), q.y);
    float s = (q.y > 0.0 && q.x * h < (h - q.y) * r) ? -1.0 : 1.0;
    return s * sqrt(min(dot(d1, d1), dot(d2, d2)));
}
float map(vec3 p, out int id) {
    float d = p.y; id = 0;                                       // the ground
    float s = length(p - vec3(-0.9, 0.5, 0.2)) - 0.5;            if (s < d) { d = s; id = 1; }   // ball
    vec3 q = p - vec3(0.55, 0.45, 0.45); q = vec3(q.x, q.z, -q.y);  // the ring stands up
    s = sdTorus(q, vec2(0.35, 0.1));                              if (s < d) { d = s; id = 2; }
    s = sdBox(p - vec3(0.15, 0.3, -0.75), vec3(0.45, 0.25, 0.25), 0.05); if (s < d) { d = s; id = 3; }   // box
    s = sdCone(p - vec3(1.35, 0.0, -0.3), 0.9, 0.35);            if (s < d) { d = s; id = 4; }   // cone
    return d;
}
float map(vec3 p) { int id; return map(p, id); }
vec3 normalAt(vec3 p) {
    vec2 e = vec2(1e-3, 0.0);
    return normalize(vec3(map(p + e.xyy) - map(p - e.xyy), map(p + e.yxy) - map(p - e.yxy), map(p + e.yyx) - map(p - e.yyx)));
}
// what a ray sees: t (the distance, 1e9 if it hits nothing), the shape's id, and how close it came
struct Hit { float t; int id; float closest; };
Hit march(vec3 ro, vec3 rd) {
    Hit h = Hit(1e9, -1, 1e9);
    float t = 0.0;
    for (int i = 0; i < 160; i++) {
        int id;
        float d = map(ro + t * rd, id);
        if (id != 0) h.closest = min(h.closest, d / max(t, 1e-3));   // as an angle, for outlines and edges
        if (d < 1e-4 * (1.0 + t)) { h.t = t; h.id = id; break; }
        t += d;
        if (t > 30.0) break;
    }
    return h;
}
float shadow(vec3 p, vec3 l) {                                 // 1 lit, 0 in shadow (sharp)
    float t = 0.02;
    for (int i = 0; i < 80; i++) { float d = map(p + t * l); if (d < 1e-4) return 0.0; t += d; if (t > 10.0) break; }
    return 1.0;
}
const vec3 LIGHT = normalize(vec3(-0.6, 0.8, 0.5));
// the camera turns slowly around the still life
vec3 camera(vec2 frag, out vec3 ro) {
    float a = 0.25 * sin(0.2 * time);
    ro = vec3(2.9 * sin(a), 1.6, 2.9 * cos(a));
    vec3 f = normalize(vec3(0.2, 0.3, -0.15) - ro), r = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u = cross(r, f);
    vec2 q = (2.0 * frag - resolution) / resolution.y;
    return normalize(1.9 * f + q.x * r + q.y * u);
}
// everything a style needs about one pixel: depth, normal, id, n.v, light, shadow
struct Look { float t; int id; vec3 p, n, v; float nv, nl, lit, closest; };
Look look(vec2 frag) {
    vec3 ro, rd = camera(frag, ro);
    Hit h = march(ro, rd);
    Look k;
    k.t = h.t; k.id = h.id; k.closest = h.closest; k.v = -rd;
    k.p = ro + min(h.t, 30.0) * rd;
    k.n = h.id >= 0 ? normalAt(k.p) : vec3(0.0, 1.0, 0.0);
    k.nv = dot(k.n, k.v);
    k.nl = dot(k.n, LIGHT);
    k.lit = h.id >= 0 && k.nl > 0.0 ? shadow(k.p + 2e-3 * k.n, LIGHT) : 0.0;
    return k;
}
vec3 baseColor(int id) {
    if (id == 0) return vec3(0.85, 0.8, 0.7);
    if (id == 1) return vec3(0.9, 0.35, 0.25);
    if (id == 2) return vec3(0.95, 0.75, 0.2);
    if (id == 3) return vec3(0.3, 0.55, 0.85);
    if (id == 4) return vec3(0.35, 0.7, 0.45);
    return vec3(0.0);
}
// outlines, from the pixel and its right and upper neighbors: the shape changes (another id, or a big
// jump in depth), or n.v crosses 0 (the contour), or the normal turns sharply (a crease)
float outline(Look a, Look b, Look c, float width) {
    float line = 0.0;
    for (int k = 0; k < 2; k++) {
        Look o = b;                                      // (WebGL allows no ?: between structures)
        if (k == 1) o = c;
        if (o.id != a.id) line = 1.0;
        else if (a.id >= 0) {
            if (abs(o.t - a.t) > 0.05 * a.t) line = 1.0;                       // a fold hides another part
            if (dot(o.n, a.n) < 0.8) line = max(line, 0.8);                    // a crease
        }
    }
    // the contour: where n.v reaches 0. Its slope across pixels sets the width, in pixels
    if (a.id >= 0) {
        float slope = max(abs(b.nv - a.nv), abs(c.nv - a.nv)) + 1e-4;
        line = max(line, clamp(width - a.nv / slope, 0.0, 1.0));
    }
    return line;
}

// ---- Five styles: each takes a pixel and returns its color ----
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {                                          // value noise (chapter 6)
    vec2 i = floor(p), f = fract(p), u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { s += a * noise(p); p *= 2.03; a *= 0.5; } return s; }
const vec3 PAPER = vec3(0.95, 0.93, 0.88);

// 1. Toon: n.l in three flat bands, a sharp highlight, sharp shadows
vec3 toon(vec2 frag) {
    Look k = look(frag);
    if (k.id < 0) return PAPER;
    float light = min(k.nl, k.lit);
    float band = light < 0.2 ? 0.45 : light < 0.6 ? 0.75 : 1.0;
    vec3 col = baseColor(k.id) * band;
    if (k.lit > 0.5 && k.id != 0 && dot(reflect(-LIGHT, k.n), k.v) > 0.97) col = mix(col, vec3(1.0), 0.8);
    return col;
}
// 2. Ink: the outlines alone
vec3 ink(vec2 frag) {
    Look a = look(frag), b = look(frag + vec2(1.0, 0.0)), c = look(frag + vec2(0.0, 1.0));
    return mix(PAPER, vec3(0.08), outline(a, b, c, 1.5));
}
// 3. Hatching: the darker the tone, the more layers of lines (at 45 degrees, then across, then flat),
// and the thicker they are; lines wobble a little, and the outlines are drawn over them
vec3 hatch(vec2 frag) {
    Look a = look(frag), b = look(frag + vec2(1.0, 0.0)), c = look(frag + vec2(0.0, 1.0));
    float tone = 1.0;
    if (a.id >= 0) tone = 0.15 + 0.85 * clamp(min(a.nl, a.lit), 0.0, 1.0);
    float px = resolution.y / 540.0, spacing = 6.0 * px;
    float ink_ = 0.0;
    vec2 dirs[3] = vec2[3](vec2(0.7071, 0.7071), vec2(0.7071, -0.7071), vec2(1.0, 0.0));
    float limits[3] = float[3](0.7, 0.45, 0.25);
    for (int k = 0; k < 3; k++) {
        vec2 d = dirs[k];
        float along = dot(frag, vec2(-d.y, d.x)), across = dot(frag, d) / spacing + 0.4 * noise(vec2(along / (40.0 * px), float(k) * 7.0));
        float dist = abs(fract(across) - 0.5) * spacing;           // to the nearest line of this layer
        float w = clamp((limits[k] - tone) * 2.5, 0.0, 1.0) * 0.45 * spacing;
        ink_ = max(ink_, clamp(w - dist + 0.5, 0.0, 1.0) * clamp(2.0 * w, 0.0, 1.0));   // no line where w is 0
    }
    ink_ = max(ink_, outline(a, b, c, 1.5));
    return mix(PAPER * (0.97 + 0.03 * hash(floor(frag))), vec3(0.1, 0.1, 0.15), ink_);
}
// 4. Watercolor: wobbly shapes (the pixel's position is pushed around by noise before tracing), two
// tones of each pigment, darker at the edges where pigment gathers, grain from the paper
vec3 water(vec2 frag) {
    float px = resolution.y / 540.0;
    vec2 wob = 4.0 * px * (vec2(fbm(frag / (60.0 * px)), fbm(frag / (60.0 * px) + 5.2)) - 0.5);
    vec2 f = frag + wob;
    Look a = look(f), b = look(f + vec2(3.0 * px, 0.0)), c = look(f + vec2(0.0, 3.0 * px));
    if (a.id < 0) return PAPER;
    float light = min(a.nl, a.lit);
    float wash = 0.55 + 0.45 * smoothstep(0.05, 0.25, light + 0.15 * (fbm(frag / (25.0 * px)) - 0.5));
    vec3 pigment = baseColor(a.id);
    float edge = outline(a, b, c, 4.0);                          // within a few pixels of an edge
    float density = (1.0 - wash) * 0.9 + 0.35 + 0.25 * edge;     // how much pigment covers the paper
    density *= 0.85 + 0.3 * fbm(frag / (8.0 * px));             // the paper's grain
    vec3 col = mix(PAPER, pigment * 0.9, clamp(density, 0.0, 1.0));
    return col * (1.0 - 0.15 * edge * (1.0 - wash));
}
// 5. Pixel art: the picture in blocks of BLOCK pixels, a 12-color palette, ordered dithering
// (Bayer's 4 by 4 pattern) between neighboring colors, and a one-block outline
const vec3 PALETTE[12] = vec3[12](vec3(0.08, 0.07, 0.1), vec3(0.95, 0.93, 0.85), vec3(0.82, 0.76, 0.64), vec3(0.6, 0.52, 0.42),
    vec3(0.92, 0.36, 0.25), vec3(0.55, 0.18, 0.16), vec3(0.98, 0.78, 0.22), vec3(0.7, 0.48, 0.1),
    vec3(0.33, 0.58, 0.9), vec3(0.17, 0.3, 0.55), vec3(0.38, 0.75, 0.45), vec3(0.17, 0.42, 0.27));
float bayer(ivec2 p) {                                         // the 4 by 4 Bayer threshold, 0..1
    int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
    return (float(m[(p.y & 3) * 4 + (p.x & 3)]) + 0.5) / 16.0;
}
vec3 pixelArt(vec2 frag) {
    float block = floor(resolution.y / 90.0);
    vec2 cell = floor(frag / block), center = (cell + 0.5) * block;
    Look a = look(center), b = look(center + vec2(block, 0.0)), c = look(center + vec2(0.0, block));
    vec3 col = toon(center);
    // dithering: nudge the color by the cell's threshold, then take the nearest palette color
    col += (bayer(ivec2(cell)) - 0.5) * 0.12;
    float best = 1e9; vec3 pick = col;
    for (int i = 0; i < 12; i++) { vec3 d = PALETTE[i] - col; float e = dot(d, d); if (e < best) { best = e; pick = PALETTE[i]; } }
    bool edge = b.id != a.id || c.id != a.id || (a.id > 0 && (abs(b.t - a.t) > 0.05 * a.t || abs(c.t - a.t) > 0.05 * a.t));
    if (a.id >= 0 && edge) pick = PALETTE[0];
    return pick;
}

// Medium: hatching that stays on the surface. The lines are drawn in the world's coordinates, not the
// screen's: one family along height (y), one along x + z. A fixed spacing in the world would crowd far
// away, so the spacing follows the distance t, rounded to a power of 2, and two neighboring powers fade
// into each other (the idea of Praun and colleagues' tonal art maps, without textures).
vec3 surfaceHatch(vec2 frag) {
    Look a = look(frag), b = look(frag + vec2(1.0, 0.0)), c = look(frag + vec2(0.0, 1.0));
    if (a.id < 0) return PAPER;
    float tone = 0.15 + 0.85 * clamp(min(a.nl, a.lit), 0.0, 1.0);
    float want = 0.012 * a.t * 540.0 / resolution.y * 1.6;     // about 6 pixels between lines
    float level = log2(want), lo = exp2(floor(level)), fade = fract(level);
    float ink_ = 0.0;
    float limits[2] = float[2](0.7, 0.45);
    for (int k = 0; k < 2; k++) {
        vec3 axis = k == 0 ? vec3(0.0, 1.0, 0.0) : vec3(0.7071, 0.0, 0.7071);
        float coord = dot(a.p, axis);
        // how much coord changes from one pixel to the next: from the neighbors' rays
        float step_ = max(abs(dot(b.p, axis) - coord), abs(dot(c.p, axis) - coord)) + 1e-5;
        float w = clamp((limits[k] - tone) * 2.5, 0.0, 1.0) * 0.3;     // half the line's width, as a fraction of the spacing
        float l1 = clamp((w - abs(fract(coord / lo) - 0.5)) * lo / step_ + 0.5, 0.0, 1.0);
        float l2 = clamp((w - abs(fract(coord / (2.0 * lo)) - 0.5)) * 2.0 * lo / step_ + 0.5, 0.0, 1.0);
        ink_ = max(ink_, mix(l1, l2, fade) * clamp(4.0 * w, 0.0, 1.0));
    }
    ink_ = max(ink_, outline(a, b, c, 1.5));
    return mix(PAPER, vec3(0.1, 0.1, 0.15), ink_);
}
void main(void) { fragColor = vec4(surfaceHatch(gl_FragCoord.xy), 1.0); }
