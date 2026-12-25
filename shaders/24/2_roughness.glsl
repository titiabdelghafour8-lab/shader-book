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

// Seven spheres, from smooth (left) to rough (right), lit by one small, bright light. Top: gold.
// Bottom: red plastic, a matte red under a clear, colorless reflection.
const vec3 GOLD = vec3(1.0, 0.766, 0.336);         // gold's reflectance, straight on
void main(void) {
    vec2 q = gl_FragCoord.xy / resolution.y;
    float cols = 7.0, size = resolution.x / resolution.y / cols;
    vec2 cell = vec2(floor(q.x / size), q.y < 0.5 ? 0.0 : 1.0);
    vec2 c = vec2((cell.x + 0.5) * size, 0.25 + 0.5 * cell.y);
    vec2 d = (q - c) / (0.42 * min(size, 0.5));
    vec3 col = vec3(0.12, 0.12, 0.13) + 0.05 * q.y;
    if (dot(d, d) < 1.0) {
        vec3 n = vec3(d, sqrt(1.0 - dot(d, d))), v = vec3(0.0, 0.0, 1.0);
        float ang = 0.5 * time;
        vec3 l = normalize(vec3(1.2 * cos(ang), 1.0, 1.2 * sin(ang) + 0.8));
        float rough = 0.05 + 0.95 * cell.x / (cols - 1.0), a = rough * rough;
        float nl = max(dot(n, l), 0.0);
        vec3 light = vec3(4.0) * nl;
        if (cell.y > 0.5) col = specular(n, v, l, GOLD, a) * light + GOLD * 0.03;             // metal: no diffuse
        else {
            vec3 F = fresnel(vec3(0.04), max(dot(n, v), 0.0));
            col = specular(n, v, l, vec3(0.04), a) * light + (1.0 - F) * vec3(0.6, 0.06, 0.05) / PI * light + vec3(0.6, 0.06, 0.05) * 0.03;
        }
    }
    col = 1.0 - exp(-col);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
