#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;     // KodeLife's Previous Frame, at RGBA 32F: the running average so far
out vec4 fragColor;

// random numbers: a hash (PCG), stepped along a state that each pixel owns
uint pcg(uint v) {
    uint s = v * 747796405u + 2891336453u;
    uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
    return (w >> 22u) ^ w;
}
uint seed;
float rnd() { seed = pcg(seed); return float(seed >> 8u) / 16777216.0; }
vec3 tone(vec3 x) { return x / (1.0 + x); }      // keeps bright values below 1
vec3 untone(vec3 y) { return y / max(1.0 - y, 1e-4); }

// add one more value to this pixel's average; the memory holds the average with the display's gamma
// (after a curve that keeps bright values below 1) and the number of samples in alpha
vec4 accumulate(vec3 value, int maxSamples) {
    vec4 old = texelFetch(prevFrame, ivec2(gl_FragCoord.xy), 0);
    float n = old.a;
    if (n >= float(maxSamples)) return old;
    vec3 avg = n < 0.5 ? value : mix(untone(pow(old.rgb, vec3(2.2))), value, 1.0 / (n + 1.0));
    return vec4(pow(tone(avg), vec3(1.0 / 2.2)), n + 1.0);
}

// ---- Light inside a slab of skin: a random walk ----
// Units: millimeters. The slab fills y < 0; its top, y = 0, is where light enters and leaves.
// Each color has its own coefficients (Jensen and colleagues' "Skin1", per mm): sigma_s' scatters,
// sigma_a absorbs. Scattering is taken as the same in every direction, with sigma_s' already
// corrected for skin's forward scattering (see the text). The surface is taken as invisible:
// light crosses it without bending or reflecting.
vec3 SIGMA_S = vec3(0.74, 0.88, 1.01), SIGMA_A = vec3(0.032, 0.17, 0.48);
vec3 isotropic() {                                 // a uniform direction on the sphere
    float z = 2.0 * rnd() - 1.0, phi = 2.0 * 3.14159265 * rnd(), r = sqrt(max(1.0 - z * z, 0.0));
    return vec3(r * cos(phi), z, r * sin(phi));
}
// Follow one color c of the light that enters at p going in direction d; return where it leaves
// through the top (y = 0), or a point with y > 1 if it was absorbed or wandered too long.
vec3 walk(vec3 p, vec3 d, int c) {
    float st = SIGMA_S[c] + SIGMA_A[c], albedo = SIGMA_S[c] / st;
    for (int i = 0; i < 400; i++) {
        float t = -log(1.0 - rnd()) / st;          // how far before something happens: exponential
        if (d.y > 0.0 && p.y + t * d.y >= 0.0) return p - d * (p.y / d.y);   // it reaches the top
        p += t * d;
        if (rnd() > albedo) return vec3(0.0, 2.0, 0.0);                     // absorbed
        d = isotropic();                                                    // scattered
    }
    return vec3(0.0, 2.0, 0.0);
}

// Medium: real skin scatters forward: Henyey-Greenstein with g = 0.8 (chapter 21). Left: as in
// 1_glow, scattering the same in every direction with sigma_s'. Right: forward scattering, with the
// real sigma_s = sigma_s' / (1 - g), five times more often. The two glows should match.
float G = 0.0;
vec3 henyeyGreenstein(vec3 d, float g) {          // a new direction, at angle theta from d
    float u = rnd(), cosT;
    if (abs(g) < 1e-3) cosT = 2.0 * u - 1.0;
    else { float s = (1.0 - g * g) / (1.0 - g + 2.0 * g * u); cosT = (1.0 + g * g - s * s) / (2.0 * g); }
    float sinT = sqrt(max(1.0 - cosT * cosT, 0.0)), phi = 6.2831853 * rnd();
    vec3 t = normalize(cross(d, abs(d.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
    return sinT * cos(phi) * t + sinT * sin(phi) * cross(d, t) + cosT * d;
}
vec3 walkHG(vec3 p, vec3 d, int c) {
    float ss = SIGMA_S[c] / (1.0 - G), st = ss + SIGMA_A[c], albedo = ss / st;
    for (int i = 0; i < 2000; i++) {
        float t = -log(1.0 - rnd()) / st;
        if (d.y > 0.0 && p.y + t * d.y >= 0.0) return p - d * (p.y / d.y);
        p += t * d;
        if (rnd() > albedo) return vec3(0.0, 2.0, 0.0);
        d = henyeyGreenstein(d, G);
    }
    return vec3(0.0, 2.0, 0.0);
}
void main(void) {
    seed = pcg(uint(gl_FragCoord.x) * 1973u + uint(gl_FragCoord.y) * 9277u + uint(texelFetch(prevFrame, ivec2(gl_FragCoord.xy), 0).a) * 26699u);
    vec2 q = (2.0 * gl_FragCoord.xy - resolution) / resolution.y * 8.0;   // mm
    bool right = gl_FragCoord.x > 0.5 * resolution.x;
    G = right ? 0.8 : 0.0;
    vec3 sum = vec3(0.0);
    for (int k = 0; k < 4; k++) {
        vec2 jitter = (vec2(rnd(), rnd()) - 0.5) / resolution.y * 16.0;
        int c = min(int(rnd() * 3.0), 2);
        vec3 exitP = walkHG(vec3(q.x + jitter.x, 0.0, q.y + jitter.y), vec3(0.0, -1.0, 0.0), c);
        if (exitP.y < 1.0 && length(exitP.xz) < 0.5) sum[c] += 3.0;      // in the beam: lit
    }
    float E = 40.0;                                                      // the beam's brightness
    vec4 o = accumulate(E * sum / 4.0, 8192);
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.0) o.rgb = vec3(1.0);
    fragColor = o;
}
