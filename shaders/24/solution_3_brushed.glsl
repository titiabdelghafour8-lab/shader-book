#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float PI = 3.14159265;
// GGX (Walter and colleagues, 2007): how many microfacets face the half vector h. a = roughness^2.
float D_ggx(float nh, float a) {
    float a2 = a * a, d = nh * nh * (a2 - 1.0) + 1.0;
    return a2 / (PI * d * d);
}
// Smith's shadowing for GGX: the share of facets seen from direction v that aren't hidden by others
float G1(float nv, float a) {
    float a2 = a * a;
    return 2.0 * nv / (nv + sqrt(a2 + (1.0 - a2) * nv * nv));
}
vec3 fresnel(vec3 f0, float c) { return f0 + (1.0 - f0) * pow(max(1.0 - c, 0.0), 5.0); }   // Schlick
// The microfacet BRDF: D G F / (4 (n.l)(n.v))
vec3 specular(vec3 n, vec3 v, vec3 l, vec3 f0, float a) {
    vec3 h = normalize(v + l);
    float nl = max(dot(n, l), 0.0), nv = max(dot(n, v), 1e-4), nh = max(dot(n, h), 0.0);
    return D_ggx(nh, a) * G1(nl, a) * G1(nv, a) * fresnel(f0, max(dot(v, h), 0.0)) / (4.0 * nl * nv + 1e-6);
}

// Solution 3: brushed aluminum. The first three spheres are brushed around their vertical axis, less and
// less strongly; the last one is not brushed at all.
// Four materials in a photo studio: gold, red plastic, white ceramic, blue car paint. The studio is a
// big softbox at the upper left, a strip light at the right, a dark backdrop and a grey floor. Each pixel
// adds up the studio's light over each layer of its material, with 144 directions per layer, chosen where
// the layer reflects most (chapter 26 says why this is allowed).

vec3 studio(vec3 d) {
    vec3 c = mix(vec3(0.03), vec3(0.09, 0.09, 0.1), clamp(d.y * 0.5 + 0.5, 0.0, 1.0));
    if (d.y < -0.05) c = vec3(0.06, 0.057, 0.055);                                    // the floor, far below
    vec3 box = normalize(vec3(-0.6, 0.65, 0.45));                                     // the softbox: a bright square
    vec3 bu = normalize(cross(box, vec3(0, 1, 0))), bv = cross(bu, box);
    vec2 bp = vec2(dot(d, bu), dot(d, bv)) / max(dot(d, box), 1e-3);
    if (dot(d, box) > 0.0) c += vec3(3.0, 2.9, 2.75) * smoothstep(0.75, 0.45, max(abs(bp.x), abs(bp.y)));
    vec3 strip = normalize(vec3(0.9, 0.15, -0.3));                                    // the strip: tall and thin
    vec3 su = normalize(cross(strip, vec3(0, 1, 0)));
    vec2 sp = vec2(dot(d, su), d.y) / max(dot(d, strip), 1e-3);
    if (dot(d, strip) > 0.0) c += vec3(2.0, 2.3, 2.6) * smoothstep(0.09, 0.06, abs(sp.x)) * smoothstep(0.9, 0.8, abs(sp.y));
    return c;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
mat3 frame(vec3 n) {                                 // two directions perpendicular to n, and n
    vec3 t = normalize(cross(abs(n.y) < 0.9 ? vec3(0, 1, 0) : vec3(1, 0, 0), n));
    return mat3(t, cross(n, t), n);
}
// Light reflected by a GGX layer: average of the studio over facet directions drawn from D(h) cos(h)
vec3 glossy(vec3 n, vec3 v, vec3 f0, float rough, float shift) {
    float a = rough * rough;
    mat3 B = frame(n);
    vec3 sum = vec3(0.0);
    for (int i = 0; i < 144; i++) {
        float u = (float(i % 12) + fract(shift * 13.7 + 0.37 * float(i / 12))) / 12.0;   // a 12 x 12 grid of (u, angle), shifted per pixel
        float ph = 2.0 * PI * (float(i / 12) + fract(shift * 7.3)) / 12.0;
        float ct = sqrt((1.0 - u) / (1.0 + (a * a - 1.0) * u)), st = sqrt(1.0 - ct * ct);
        vec3 h = B * vec3(st * cos(ph), st * sin(ph), ct);
        vec3 l = reflect(-v, h);
        float nl = dot(n, l), nv = max(dot(n, v), 1e-4);
        if (nl <= 0.0) continue;
        vec3 c = studio(l) * fresnel(f0, max(dot(v, h), 0.0)) * G1(nl, a) * G1(nv, a) * max(dot(v, h), 0.0) / (nv * ct);
        sum += min(c, vec3(6.0));                  // rare huge samples make sparkles: capped (this darkens a little)
    }
    return sum / 144.0;
}
vec3 matte(vec3 n, vec3 albedo, float shift) {      // a matte layer: average of the studio, weighted by cos
    mat3 B = frame(n);
    vec3 sum = vec3(0.0);
    for (int i = 0; i < 144; i++) {
        float u = (float(i % 12) + fract(shift * 11.3 + 0.37 * float(i / 12))) / 12.0;
        float ph = 2.0 * PI * (float(i / 12) + fract(shift * 5.1)) / 12.0;
        vec3 l = B * vec3(sqrt(u) * cos(ph), sqrt(u) * sin(ph), sqrt(1.0 - u));   // drawn with density cos / pi
        sum += studio(l);
    }
    return albedo * sum / 144.0;
}

// Anisotropic GGX: facets tilt little along the brushing (x of the frame), much more across it (y).
float G1aniso(vec3 w, float ax, float ay) {        // w in the frame (tangent, bitangent, normal)
    float a2 = (ax * ax * w.x * w.x + ay * ay * w.y * w.y) / max(1.0 - w.z * w.z, 1e-6);   // roughness seen along w
    return 2.0 * w.z / (w.z + sqrt(a2 * (1.0 - w.z * w.z) + w.z * w.z));
}
vec3 brushed(vec3 n, vec3 t, vec3 v, vec3 f0, float ax, float ay, float shift) {
    mat3 B = mat3(t, cross(n, t), n);
    vec3 vl = transpose(B) * v;
    vec3 sum = vec3(0.0);
    for (int i = 0; i < 144; i++) {
        float u = (float(i % 12) + fract(shift * 13.7 + 0.37 * float(i / 12))) / 12.0;
        float ph = 2.0 * PI * (float(i / 12) + fract(shift * 7.3)) / 12.0;
        // a facet of the isotropic GGX with roughness 1, then its slopes stretched by ax and ay
        float slope = sqrt(u / (1.0 - u));
        vec3 hl = normalize(vec3(-ax * slope * cos(ph), -ay * slope * sin(ph), 1.0));
        vec3 ll = reflect(-vl, hl);
        if (ll.z <= 0.0 || vl.z <= 0.0) continue;
        vec3 c = studio(B * ll) * fresnel(f0, max(dot(vl, hl), 0.0)) * G1aniso(ll, ax, ay) * G1aniso(vl, ax, ay) * max(dot(vl, hl), 0.0) / (vl.z * hl.z);
        sum += min(c, vec3(6.0));
    }
    return sum / 144.0;
}
vec3 shade(int m, vec3 n, vec3 v, vec3 p, float shift) {
    vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), n));       // brushed around the vertical axis
    float ax = 0.05 + 0.1 * float(m), ay = 0.5;               // from left to right: more and more even
    if (m == 3) { ax = 0.3; ay = 0.3; }                       // the last one: not brushed, for comparison
    return brushed(n, t, v, vec3(0.913, 0.921, 0.925), ax, ay, shift);   // aluminum
}

void main(void) {
    vec2 q = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float a = 0.25 * sin(0.3 * time);
    vec3 ro = vec3(4.6 * sin(a), 0.9, 4.6 * cos(a));
    vec3 f = normalize(-ro), r = normalize(cross(f, vec3(0, 1, 0))), u = cross(r, f);
    vec3 rd = normalize(2.7 * f + q.x * r + q.y * u);
    vec3 col = studio(rd);
    float best = 1e9; int m = -1; vec3 n, p;
    for (int i = 0; i < 4; i++) {                                                           // four spheres in a row
        vec3 c = vec3(-1.95 + 1.3 * float(i), 0.0, 0.0);
        vec3 oc = ro - c;
        float b = dot(oc, rd), h = b * b - dot(oc, oc) + 0.36;
        if (h > 0.0) { float t = -b - sqrt(h); if (t > 0.0 && t < best) { best = t; m = i; p = ro + t * rd; n = (p - c) / 0.6; } }
    }
    if (m >= 0) col = shade(m, n, -rd, p, hash(gl_FragCoord.xy));
    col = 1.0 - exp(-1.2 * col);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
