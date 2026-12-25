#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;     // KodeLife's Previous Frame: this shader's own last picture
out vec4 fragColor;

// Solution 3: form factors from four points per patch: the corners lose less light.
// A room lit by one window. Its six walls are cut into 16 x 16 patches. The bottom-left corner of the
// picture, 96 x 16 pixels, is the room's memory: one pixel per patch, holding the light that patch
// reflects from the others. Each half second, those pixels do one bounce: they add up the light of
// every other patch, and multiply by their color. After 12 bounces it starts again from 0.
// The rest of the picture is the room, seen from a corner, with that light on its walls.

const vec3 ROOM = vec3(4.0, 2.6, 5.0);         // meters: x from the left wall, y up, z from the far wall
const int N = 16;                               // patches per side of a wall
const vec3 SUN = vec3(-0.62, 0.5, 0.6) / 0.9295;  // toward the sun: it shines in through the window, at x = 0
const vec3 SUNLIGHT = vec3(6.0, 5.4, 4.6);      // radiosity of a white surface facing the sun (arbitrary units)
const vec3 SKY = vec3(1.2, 1.5, 2.0);           // radiosity of the window's sky

// Wall w (0 floor, 1 ceiling, 2 left, 3 right, 4 far, 5 near): a point from (u, v) in 0..1, its normal
vec3 wallPoint(int w, vec2 uv) {
    if (w == 0) return vec3(uv.x * ROOM.x, 0.0, uv.y * ROOM.z);
    if (w == 1) return vec3(uv.x * ROOM.x, ROOM.y, uv.y * ROOM.z);
    if (w == 2) return vec3(0.0, uv.y * ROOM.y, uv.x * ROOM.z);
    if (w == 3) return vec3(ROOM.x, uv.y * ROOM.y, uv.x * ROOM.z);
    if (w == 4) return vec3(uv.x * ROOM.x, uv.y * ROOM.y, 0.0);
    return vec3(uv.x * ROOM.x, uv.y * ROOM.y, ROOM.z);
}
vec3 wallNormal(int w) {
    return w == 0 ? vec3(0, 1, 0) : w == 1 ? vec3(0, -1, 0) : w == 2 ? vec3(1, 0, 0) : w == 3 ? vec3(-1, 0, 0) : w == 4 ? vec3(0, 0, 1) : vec3(0, 0, -1);
}
float wallArea(int w) { return (w < 2 ? ROOM.x * ROOM.z : w < 4 ? ROOM.y * ROOM.z : ROOM.x * ROOM.y) / float(N * N); }
vec3 albedo(int w, vec3 p) {                    // how much of each color the walls reflect
    if (w == 0) return vec3(0.55, 0.38, 0.22);  // a wooden floor
    if (w == 3) return vec3(0.75, 0.3, 0.25);   // a red wall
    return vec3(0.78, 0.76, 0.72);              // white paint
}
bool inWindow(vec3 p) { return p.x < 1e-3 && p.y > 0.95 && p.y < 2.1 && p.z > 1.55 && p.z < 3.45; }
// Light that comes straight from outside: radiosity of the point p of wall w (before any bounce)
vec3 emitted(int w, vec3 p) {
    if (w == 2 && inWindow(p)) return SKY;     // the window glows with the sky; it reflects nothing
    vec3 n = wallNormal(w);
    float c = dot(n, SUN);
    if (c <= 0.0) return vec3(0.0);
    vec3 q = p + SUN * (-p.x / SUN.x);         // where the ray toward the sun crosses the window's wall
    return inWindow(q) ? albedo(w, p) * SUNLIGHT * c : vec3(0.0);
}
// The memory: the reflected light of patch (i, j) of wall w, stored as x / (1 + x), and the bounce count
vec4 memory(int w, int i, int j) { return texelFetch(prevFrame, ivec2(w * N + i, j), 0); }
vec3 decode(vec3 s) { return s / max(1.0 - s, 1e-4); }

vec3 bounce(int w, int i, int j) {               // one step: B_i = rho_i * sum_j F_ij (E_j + T_j)
    vec3 p = wallPoint(w, (vec2(i, j) + 0.5) / float(N)), n = wallNormal(w);
    vec3 sum = vec3(0.0);
    for (int w2 = 0; w2 < 6; w2++) {
        if (w2 == w) continue;                    // a flat wall doesn't see itself
        vec3 n2 = wallNormal(w2);
        float a2 = wallArea(w2);
        for (int j2 = 0; j2 < N; j2++)
            for (int i2 = 0; i2 < N; i2++) {
                vec3 p2 = wallPoint(w2, (vec2(i2, j2) + 0.5) / float(N));
                float F = 0.0;
                for (int k = 0; k < 4; k++) {     // solution 3: four points of patch j instead of its center
                    vec2 o = (vec2(k % 2, k / 2) - 0.5) * 0.5;
                    vec3 d = wallPoint(w2, (vec2(i2, j2) + 0.5 + o) / float(N)) - p; float r2 = dot(d, d);
                    vec3 e = d * inversesqrt(r2);
                    F += max(dot(n, e), 0.0) * max(-dot(n2, e), 0.0) * 0.25 * a2 / (3.14159265 * r2 + 0.25 * a2);
                }
                sum += F * (emitted(w2, p2) + decode(memory(w2, i2, j2).rgb));
            }
    }
    return (w == 2 && inWindow(p)) ? vec3(0.0) : albedo(w, p) * sum;
}

// For the view: the bounced light at any point of wall w, between the patch centers (bilinear)
vec3 bounced(int w, vec2 uv) {
    vec2 g = uv * float(N) - 0.5;
    ivec2 a = clamp(ivec2(floor(g)), ivec2(0), ivec2(N - 1)), b = min(a + 1, ivec2(N - 1));
    vec2 f = clamp(g - vec2(a), 0.0, 1.0);
    vec3 c00 = decode(memory(w, a.x, a.y).rgb), c10 = decode(memory(w, b.x, a.y).rgb);
    vec3 c01 = decode(memory(w, a.x, b.y).rgb), c11 = decode(memory(w, b.x, b.y).rgb);
    return mix(mix(c00, c10, f.x), mix(c01, c11, f.x), f.y);
}

void main(void) {
    ivec2 px = ivec2(gl_FragCoord.xy);
    int target = int(mod(floor(2.0 * time), 13.0));        // bounces wanted now: 0, 1, ..., 12, then again
    if (px.x < 6 * N && px.y < N) {                          // the memory
        int w = px.x / N, i = px.x % N, j = px.y;
        vec4 old = memory(w, i, j);
        int done = int(old.a * 255.0 + 0.5);
        if (target == 0 || done > target) { fragColor = vec4(0.0); return; }       // start again: no bounce yet
        if (done == target) { fragColor = old; return; }                            // wait for the next half second
        vec3 b = bounce(w, i, j);
        fragColor = vec4(b / (1.0 + b), float(done + 1) / 255.0);
        return;
    }
    // the room: a camera in the near right corner
    vec2 q = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 ro = vec3(3.5, 1.5, 4.6);
    vec3 f = normalize(vec3(1.2, 1.0, 1.4) - ro), r = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u = cross(r, f);
    vec3 rd = normalize(1.1 * f + q.x * r + q.y * u);
    // where the ray leaves the box: the nearest wall in front
    vec3 tWall = (step(0.0, rd) * ROOM - ro) / rd;
    float t = min(tWall.x, min(tWall.y, tWall.z));
    vec3 p = ro + t * rd;
    int w; vec2 uv;
    if (t == tWall.y) { w = rd.y < 0.0 ? 0 : 1; uv = vec2(p.x / ROOM.x, p.z / ROOM.z); }
    else if (t == tWall.x) { w = rd.x < 0.0 ? 2 : 3; uv = vec2(p.z / ROOM.z, p.y / ROOM.y); }
    else { w = rd.z < 0.0 ? 4 : 5; uv = vec2(p.x / ROOM.x, p.y / ROOM.y); }
    vec3 B = emitted(w, p) + ((w == 2 && inWindow(p)) ? vec3(0.0) : bounced(w, uv));
    vec3 col = B / 3.14159265;                                // radiance from radiosity, for a matte wall
    col = 1.0 - exp(-1.6 * col);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
