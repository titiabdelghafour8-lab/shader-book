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
uniform sampler2D prevFrame;     // KodeLife's Previous Frame, at RGBA 32F: the dye, one frame ago

// Dye carried by a moving fluid. The velocity is given (a few whirls that drift); the dye isn't.
// Hard: left, the backward step of 1_advect. Right: MacCormack's correction. Step backward as usual,
// getting a; from a, step forward again, getting b: where the method were perfect, b would be the old
// dye. Half the difference is the error: add it back. Then clamp to the dye's range around the point we
// read, so the correction never makes new extremes (Selle and colleagues' version).
// Units: the picture is 1 high; a cell is one pixel.
const float DT = 1.0 / 60.0;

vec2 velocity(vec2 p, float t) {               // p in units: a sum of whirls, each turning around a center
    vec2 v = vec2(0.0);
    for (int i = 0; i < 4; i++) {
        float fi = float(i);
        vec2 c = vec2(0.5 + 0.3 * sin(0.3 * t + 2.0 * fi), 0.5 + 0.25 * cos(0.23 * t + 1.7 * fi));
        vec2 d = p - c;
        float s = (i % 2 == 0 ? 1.0 : -1.0) * 0.6;
        v += s * vec2(-d.y, d.x) * exp(-dot(d, d) / 0.02);   // a whirl, 0.14 wide
    }
    return v;
}
vec3 stripes(vec2 p) {                          // the dye at the start
    float k = step(0.5, fract(p.x * 8.0)), j = step(0.5, fract(p.y * 8.0));
    return mix(vec3(0.95, 0.45, 0.15), vec3(0.15, 0.4, 0.95), abs(k - j));
}

void main(void) {
    float w = 0.5 * resolution.x;
    bool right = gl_FragCoord.x > w;
    vec2 c = gl_FragCoord.xy;
    vec2 p = (c - vec2(right ? w : 0.0, 0.0)) / resolution.y;   // the panel's own coordinates
    if (time < 0.1) { fragColor = vec4(stripes(p), 1.0); return; }
    vec2 v = velocity(p, time) * resolution.y;                   // in cells per second
    vec3 dye;
    vec2 from = c - DT * v;
    dye = at(prevFrame, from).rgb;                                // the backward step
    if (right) {
        // b: the backward step's result, carried forward again; the backward step at a point q is
        // the old dye read at q - DT v(q)
        vec2 to = c + DT * v, q0 = floor(to - 0.5) + 0.5;
        vec3 s[4];
        for (int k = 0; k < 4; k++) {
            vec2 q = q0 + vec2(k % 2, k / 2);
            vec2 vq = velocity((q - vec2(w, 0.0)) / resolution.y, time) * resolution.y;
            s[k] = at(prevFrame, q - DT * vq).rgb;
        }
        vec2 f = to - q0;
        vec3 b = mix(mix(s[0], s[1], f.x), mix(s[2], s[3], f.x), f.y);
        vec3 fixed_ = dye + 0.5 * (cell(prevFrame, ivec2(c)).rgb - b);
        // clamp to the four cells read by the backward step
        ivec2 i = ivec2(floor(from - 0.5));
        vec3 lo = min(min(cell(prevFrame, i).rgb, cell(prevFrame, i + ivec2(1, 0)).rgb), min(cell(prevFrame, i + ivec2(0, 1)).rgb, cell(prevFrame, i + ivec2(1, 1)).rgb));
        vec3 hi = max(max(cell(prevFrame, i).rgb, cell(prevFrame, i + ivec2(1, 0)).rgb), max(cell(prevFrame, i + ivec2(0, 1)).rgb, cell(prevFrame, i + ivec2(1, 1)).rgb));
        dye = clamp(fixed_, lo, hi);
    }
    // keep each panel to itself: no dye crosses the middle line
    if (abs(gl_FragCoord.x - w) < 1.0) dye = vec3(0.4);
    fragColor = vec4(dye, 1.0);
}
