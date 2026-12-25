#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D field;         // the second pass, 2_columns: h, dx, dz on a 64 x 64 grid over 100 m
out vec4 fragColor;

// Solution 1: a calm sea, under a clearer sky. Same as 2_ocean, its first pass is solution_1_rows.
// A stormy sea. The 100 m square of waves repeats in every direction. Each point of the grid is shifted
// sideways by (dx, dz) and up by h. Where the shifts squeeze the surface so much that it would fold,
// the determinant of the map is small: the crest breaks, and the shader paints foam.
const int N = 64;
const float L = 100.0;

vec3 grid(ivec2 i) { return texelFetch(field, ivec2(i.x & (N - 1), i.y & (N - 1)), 0).rgb; }
vec3 fieldAt(vec2 xz) {                       // h, dx, dz at any point, read between grid points (bilinear)
    vec2 g = xz / L * float(N);
    ivec2 i = ivec2(floor(g)); vec2 f = fract(g);
    return mix(mix(grid(i), grid(i + ivec2(1, 0)), f.x), mix(grid(i + ivec2(0, 1)), grid(i + ivec2(1, 1)), f.x), f.y);
}
// The surface point above (x, z) comes from a grid point x0 with x0 + shift(x0) = (x, z). Two guesses find x0.
vec3 surfaceAt(vec2 xz) {
    vec2 x0 = xz;
    for (int i = 0; i < 2; i++) x0 = xz - fieldAt(x0).yz;
    return fieldAt(x0);
}
float heightAt(vec2 xz) { return surfaceAt(xz).x; }
// Small waves, for the normals only: the same square of sea, 7.3 times smaller and 8 times flatter.
float detailAt(vec2 xz) { return fieldAt(xz * 7.3 + 31.0).x / 8.0 + fieldAt(xz * 53.0 + 7.0).x / 70.0; }
float foldAt(vec2 xz) {                       // det of the map x0 -> x0 + shift(x0)
    vec2 x0 = xz;
    for (int i = 0; i < 2; i++) x0 = xz - fieldAt(x0).yz;
    float e = L / float(N);
    vec3 a = fieldAt(x0 + vec2(e, 0.0)) - fieldAt(x0 - vec2(e, 0.0));
    vec3 b = fieldAt(x0 + vec2(0.0, e)) - fieldAt(x0 - vec2(0.0, e));
    return (1.0 + a.y / (2.0 * e)) * (1.0 + b.z / (2.0 * e)) - (a.z / (2.0 * e)) * (b.y / (2.0 * e));
}
vec3 sky(vec3 d) {
    float y = max(d.y, 0.0);
    return mix(vec3(0.7, 0.8, 0.9), vec3(0.25, 0.45, 0.75), pow(y, 0.5)) + vec3(0.25, 0.24, 0.2) * pow(max(dot(d, normalize(vec3(-0.6, 0.25, 1.0))), 0.0), 6.0);
}

void main(void) {
    vec2 q = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 ro = vec3(4.0 * time, 6.0, 1.5 * time);
    vec3 f = normalize(vec3(-0.35, -0.12, 1.0)), r = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u = cross(r, f);
    vec3 rd = normalize(1.5 * f + q.x * r + q.y * u);
    vec3 col = sky(rd);
    if (rd.y < 0.0) {
        float t = 0.0, last = 1.0; bool hit = false;
        for (int i = 0; i < 80; i++) {             // march: a step of half the height above the waves
            vec3 p = ro + t * rd;
            float above = p.y - heightAt(p.xz);
            if (above < 0.02 * t / 50.0 + 0.01) { hit = true; break; }
            t += max(0.5 * above / max(-rd.y, 0.05), 0.05 * t + 0.05);
            if (t > 1500.0) break;
        }
        if (!hit) t = (0.0 - ro.y) / rd.y;         // far away: the mean level
        vec3 p = ro + t * rd;
        float e = 0.4 + 0.004 * t;                 // far away, smoother normals: no flicker
        float d = 0.05 + 0.002 * t;
        float fade = exp(-t / 300.0);
        float hx = heightAt(p.xz + vec2(e, 0.0)) - heightAt(p.xz - vec2(e, 0.0)) + fade * e / d * (detailAt(p.xz + vec2(d, 0.0)) - detailAt(p.xz - vec2(d, 0.0)));
        float hz = heightAt(p.xz + vec2(0.0, e)) - heightAt(p.xz - vec2(0.0, e)) + fade * e / d * (detailAt(p.xz + vec2(0.0, d)) - detailAt(p.xz - vec2(0.0, d)));
        vec3 n = normalize(vec3(-hx, 2.0 * e, -hz));
        float F = 0.02 + 0.98 * pow(1.0 - max(dot(-rd, n), 0.0), 5.0);   // Fresnel (Schlick)
        float h = heightAt(p.xz);
        vec3 water = vec3(0.005, 0.02, 0.025) + vec3(0.02, 0.07, 0.06) * clamp(h / 3.0 + 0.2, 0.0, 1.0);  // light through the crests
        col = mix(water, sky(reflect(rd, n)), F);
        float foam = smoothstep(0.8, 0.6, foldAt(p.xz)) * exp(-t / 400.0);
        col = mix(col, vec3(0.75, 0.78, 0.8), foam);
        col = mix(col, sky(vec3(rd.x, 0.0, rd.z)), 1.0 - exp(-t / 900.0));   // spray and rain toward the horizon
    }
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
