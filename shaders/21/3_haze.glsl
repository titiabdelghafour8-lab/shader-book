#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// The atmosphere, in kilometers, with numbers common in graphics; red, green, blue = 680, 550, 440 nm.
const float RE = 6360.0, RA = 6420.0;              // the ground's radius and the top of the air's
const float HR = 8.0, HM = 1.2;                    // how fast air and haze thin out with height
const vec3 BR = vec3(5.8e-3, 13.5e-3, 33.1e-3);    // air's scattering per km, at sea level
const float BM = 21e-3;                            // haze's scattering per km; it also absorbs a little

vec2 sphere(vec3 ro, vec3 rd, float r) {           // the two distances where a ray meets a sphere at 0
    float b = dot(ro, rd), c = dot(ro, ro) - r * r, d = b * b - c;
    if (d < 0.0) return vec2(-1e9);                // no meeting: both behind
    d = sqrt(d);
    return vec2(-b - d, -b + d);
}
vec2 densities(vec3 p) {                           // air and haze, relative to sea level
    float h = max(length(p) - RE, 0.0);
    return vec2(exp(-h / HR), exp(-h / HM));
}
vec3 extinction(vec2 depth) {                      // optical depth of air and haze -> e^-tau per color
    return exp(-(BR * depth.x + BM / 0.9 * depth.y));
}
vec3 sunlight(vec3 p, vec3 sun) {                  // how much sunlight reaches p, per color
    if (sphere(p, sun, RE).x > 0.0) return vec3(0.0);   // the Earth is in the way: night
    float len = sphere(p, sun, RA).y, step_ = len / 8.0;
    vec2 depth = vec2(0.0);
    for (int i = 0; i < 8; i++) depth += densities(p + sun * step_ * (float(i) + 0.5)) * step_;
    return extinction(depth);
}
float rayleighPhase(float mu) { return 3.0 / (16.0 * 3.14159265) * (1.0 + mu * mu); }
float hgPhase(float mu, float g) {                 // Henyey and Greenstein's phase function
    return (1.0 - g * g) / (4.0 * 3.14159265 * pow(1.0 + g * g - 2.0 * g * mu, 1.5));
}
// Single scattering along a view ray from ro, up to distance tmax: returns the light that reaches ro,
// and in .w nothing (the transmittance comes out in T).
vec3 sky(vec3 ro, vec3 rd, float tmax, vec3 sun, float haze, out vec3 T) {
    vec2 a = sphere(ro, rd, RA);
    float tEnd = min(a.y, tmax);
    vec2 g = sphere(ro, rd, RE);
    if (g.x > 0.0) tEnd = min(tEnd, g.x);
    float ds = tEnd / 16.0, mu = dot(rd, sun);
    vec2 depth = vec2(0.0);
    vec3 sumR = vec3(0.0), sumM = vec3(0.0);
    for (int i = 0; i < 16; i++) {
        vec3 p = ro + rd * ds * (float(i) + 0.5);
        vec2 d = densities(p) * ds; d.y *= haze;
        depth += d;
        vec3 light = sunlight(p, sun) * extinction(depth);
        sumR += light * d.x; sumM += light * d.y;
    }
    T = extinction(depth);
    return 20.0 * (sumR * BR * rayleighPhase(mu) + sumM * BM * hgPhase(mu, 0.76));
}
vec3 show(vec3 c) {                                // chapter 2: expose, tone map, encode
    c = 1.0 - exp(-c);
    return pow(c, vec3(1.0 / 2.2));
}

// Air and haze. Left of the moving line, air only, as in 2_sky; right of it, haze too: a glow around the
// sun, a whiter sky, and a horizon that fades. The sun is 12 degrees high.
void main(void) {
    vec2 q = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float elev = radians(12.0);
    vec3 sun = vec3(0.0, sin(elev), -cos(elev));
    vec3 ro = vec3(0.0, RE + 0.2, 0.0);
    vec3 rd = normalize(vec3(q.x, q.y * 0.9 + 0.35, -1.2));
    float line = 0.5 + 0.35 * sin(0.4 * time);
    float haze = gl_FragCoord.x / resolution.x < line ? 0.0 : 1.0;
    vec3 T;
    vec3 col = sky(ro, rd, 1e9, sun, haze, T);
    if (sphere(ro, rd, RE).x > 0.0)
        col += vec3(0.04, 0.05, 0.04) * 20.0 * sunlight(ro, sun) * max(sun.y, 0.0) * T;
    else
        col += smoothstep(0.99996, 0.99999, dot(rd, sun)) * 60.0 * T;
    col = show(col);
    col = mix(col, vec3(1.0), step(abs(gl_FragCoord.x - line * resolution.x), 1.0));
    fragColor = vec4(col, 1.0);
}
