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
uniform sampler2D prevFrame;     // KodeLife's Previous Frame, at RGBA 32F: the dye, and the vortices

// Four point vortices: tiny whirls, each turning the fluid around it with strength G (positive:
// counterclockwise). A vortex at c moves fluid at p with velocity G / (2 pi) * perp(p - c) / |p - c|^2,
// and the vortices move each other the same way. Left: two of opposite signs, which travel together in
// a straight line. Right: two of the same sign, which turn around each other. The dye shows the fluid.
// Memory: vortex k in pixel (k, 0) = (x, y, G, 0); the rest of the picture is the dye.
const int N = 4;
const float DT = 1.0 / 60.0;
const float CORE = 0.02;         // a small core, so the speed stays finite near the center
const float CYCLE = 10.0;        // start again every 10 seconds

vec2 swirl(vec2 p, vec3 vort) {  // the velocity one vortex gives at p
    vec2 d = p - vort.xy;
    return vort.z / 6.2831853 * vec2(-d.y, d.x) / (dot(d, d) + CORE * CORE);
}
vec3 start(int k, float aspect) {
    if (k == 0) return vec3(0.2 * aspect, 0.2, 0.12);         // left pair: opposite signs, side by side
    if (k == 1) return vec3(0.3 * aspect, 0.2, -0.12);
    if (k == 2) return vec3(0.68 * aspect, 0.5, 0.15);        // right pair: same sign
    return vec3(0.82 * aspect, 0.5, 0.15);
}
vec2 velocity(vec2 p, vec3 v[N]) { vec2 u = vec2(0.0); for (int k = 0; k < N; k++) u += swirl(p, v[k]); return u; }

void main(void) {
    ivec2 px = ivec2(gl_FragCoord.xy);
    float aspect = resolution.x / resolution.y;
    bool begin = mod(time, CYCLE) < 0.1;
    vec3 v[N];
    for (int k = 0; k < N; k++) v[k] = begin ? start(k, aspect) : texelFetch(prevFrame, ivec2(k, 0), 0).xyz;
    if (px.y == 0 && px.x < N) {                     // a vortex moves with what the others give it (midpoint step)
        vec3 me = v[px.x];
        vec2 u = vec2(0.0);
        for (int k = 0; k < N; k++) if (k != px.x) u += swirl(me.xy, v[k]);
        vec2 mid = me.xy + 0.5 * DT * u;
        vec2 u2 = vec2(0.0);
        for (int k = 0; k < N; k++) if (k != px.x) u2 += swirl(mid, v[k] + vec3(0.5 * DT * u, 0.0));
        fragColor = vec4(me.xy + DT * u2, me.z, 1.0);
        return;
    }
    vec2 p = gl_FragCoord.xy / resolution.y;
    if (begin) {                                     // the dye at the start: horizontal bands
        float b = step(0.5, fract(p.y * 10.0));
        fragColor = vec4(mix(vec3(0.95, 0.5, 0.2), vec3(0.15, 0.35, 0.8), b), 1.0);
        return;
    }
    vec2 back = gl_FragCoord.xy - DT * velocity(p, v) * resolution.y;    // where was this fluid?
    vec3 dye = at(prevFrame, back).rgb;
    for (int k = 0; k < N; k++) dye = mix(dye, vec3(1.0), smoothstep(0.012, 0.006, length(p - v[k].xy)));   // mark the vortices
    fragColor = vec4(dye, 1.0);
}
