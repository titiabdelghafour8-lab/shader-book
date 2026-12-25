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

// Solution 2: the furnace test for white plastic: a clear layer with F0 = 0.04 over a white matte base
// (albedo 1). The curves must stay at or below 1. Each grid line is 0.1; the plot goes from 0.5 to 1.1.
// The white furnace test. Take a perfect metal, F = 1, under a uniform white sky. It should look exactly
// as white as the sky: all the light that comes in goes out. The curves show how much does, against
// roughness (0 to 1, across), for three viewing angles: 0 (blue), 60 (green) and 80 degrees (red).
// Each point is an average over 64 x 64 microfacet directions, chosen where GGX puts its facets: a
// plain grid of the half sphere would miss the narrow lobes of smooth metals (chapter 26 explains why).
float albedo(float rough, float thetaV) {
    float a = rough * rough;
    vec3 v = vec3(sin(thetaV), 0.0, cos(thetaV));
    float sum = 0.0;
    for (int i = 0; i < 64; i++)
        for (int j = 0; j < 64; j++) {
            float u = (float(i) + 0.5) / 64.0, ph = 2.0 * PI * (float(j) + 0.5) / 64.0;
            float ct = sqrt((1.0 - u) / (1.0 + (a * a - 1.0) * u));   // a facet normal h, drawn with density D(h) cos(theta_h)
            float st = sqrt(1.0 - ct * ct);
            vec3 h = vec3(st * cos(ph), st * sin(ph), ct);
            vec3 l = reflect(-v, h);
            if (l.z <= 0.0) continue;                                     // reflected into the ground
            // the BRDF times cos, divided by the density of l: G1(l) G1(v) (v.h) / ((n.v)(n.h)), with F = 1
            sum += G1(l.z, a) * G1(v.z, a) * dot(v, h) / (v.z * ct) * fresnel(vec3(0.04), dot(v, h)).r;
        }
    float F = fresnel(vec3(0.04), v.z).r;
    return sum / (64.0 * 64.0) + (1.0 - F) * 1.0;   // solution 2: the clear layer, plus a white matte layer under it
}
void main(void) {
    vec2 uv = (gl_FragCoord.xy - 0.08 * resolution) / (0.84 * resolution);
    vec3 col = vec3(0.97, 0.96, 0.93);
    if (all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)))) {
        vec2 g = abs(fract(uv * vec2(10.0, 10.0) + 0.5) - 0.5) / 10.0 * 0.84 * resolution;
        col = mix(col, vec3(0.86), step(min(g.x, g.y), 0.6));
        float rough = max(uv.x, 0.02);
        float px = 1.0 / (0.84 * resolution.y);
        vec3 lines = vec3(albedo(rough, 0.0), albedo(rough, radians(60.0)), albedo(rough, radians(80.0)));
        lines = (lines - 0.5) / 0.6;                    // from 0.5 to 1.1
        col = mix(col, vec3(0.5), smoothstep(2.0 * px, 0.5 * px, abs(uv.y - 0.5 / 0.6)));   // the line at 1
        col = mix(col, vec3(0.2, 0.35, 0.8), smoothstep(3.0 * px, 1.0 * px, abs(uv.y - lines.x)));
        col = mix(col, vec3(0.2, 0.6, 0.25), smoothstep(3.0 * px, 1.0 * px, abs(uv.y - lines.y)));
        col = mix(col, vec3(0.85, 0.25, 0.15), smoothstep(3.0 * px, 1.0 * px, abs(uv.y - lines.z)));
    }
    fragColor = vec4(col, 1.0);
}
