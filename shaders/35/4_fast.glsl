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

// ---- Clouds: a layer from 1.5 to 3 km, flat (over 40 km, the Earth's curve lowers it by only 0.13 km)
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) {
    vec3 i = floor(x), f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
               mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
const float BOTTOM = 1.5, TOP = 3.0, COVER = 0.42, SIGMA = 40.0;   // SIGMA: extinction per km, in the thickest cloud
// Faster, 1: an octave can add at most its own amplitude. If even all the remaining ones together can't
// lift f past the threshold 1 - COVER, the cloud is 0 here: stop early. The result is exactly the same.
float cloud(vec3 p, float t) {
    vec3 q = p * vec3(0.6, 1.0, 0.6) + vec3(0.05 * t, 0.0, 0.02 * t);
    float f = 0.5 * noise(q);
    if (f + 0.46875 < 1.0 - COVER) return 0.0;               // 0.25 + 0.125 + 0.0625 + 0.03125
    f += 0.25 * noise(2.03 * q);
    if (f + 0.21875 < 1.0 - COVER) return 0.0;
    f += 0.125 * noise(4.01 * q) + 0.0625 * noise(8.05 * q) + 0.03125 * noise(16.1 * q);
    float h = (p.y - BOTTOM) / (TOP - BOTTOM);
    float shape = smoothstep(0.0, 0.15, h) * smoothstep(1.0, 0.4, h);      // round tops, flat bottoms
    return clamp((f - (1.0 - COVER)) * 4.0, 0.0, 1.0) * shape;
}
// Faster, 2: the shadow toward the sun only needs the cloud's large shapes: two octaves, not five.
float cloudLow(vec3 p, float t) {
    vec3 q = p * vec3(0.6, 1.0, 0.6) + vec3(0.05 * t, 0.0, 0.02 * t);
    float f = 0.5 * noise(q) + 0.25 * noise(2.03 * q) + 0.11;   // + the small octaves' average
    float h = (p.y - BOTTOM) / (TOP - BOTTOM);
    float shape = smoothstep(0.0, 0.15, h) * smoothstep(1.0, 0.4, h);
    return clamp((f - (1.0 - COVER)) * 4.0, 0.0, 1.0) * shape;
}
// March through the layer: returns the clouds' light, and their transmittance in .w
// Faster, 3: 32 steps instead of 64, each starting at a random fraction of a step (jitter), so the
// missing steps turn into fine grain instead of bands.
vec4 clouds(vec3 ro, vec3 rd, vec3 sun, vec3 sunColor, vec3 ambient, float t, float jitter) {
    if (rd.y <= 0.01) return vec4(0.0, 0.0, 0.0, 1.0);
    float t0 = (BOTTOM - ro.y) / rd.y, t1 = min((TOP - ro.y) / rd.y, 60.0);
    if (t0 > t1) return vec4(0.0, 0.0, 0.0, 1.0);
    float ds = (t1 - t0) / 32.0, mu = dot(rd, sun);
    float phase = mix(hgPhase(mu, 0.6), hgPhase(mu, -0.2), 0.3);     // bright toward the sun, a little backward
    vec3 light = vec3(0.0); float T = 1.0;
    for (int i = 0; i < 32; i++) {
        vec3 p = ro + rd * (t0 + ds * (float(i) + jitter));
        float d = cloud(p, t);
        if (d > 0.0) {
            float toward = 0.0;                                         // cloud between p and the sun
            for (int k = 1; k <= 4; k++) toward += cloudLow(p + sun * 0.15 * float(k), t) * 0.15;
            // light that went straight through, plus a guess for light that scattered on the way: a weaker
            // extinction stands in for the many bounces this shader doesn't follow
            vec3 lit = sunColor * (exp(-SIGMA * toward) + 0.3 * exp(-0.25 * SIGMA * toward)) * phase + ambient;
            float a = exp(-SIGMA * d * ds);
            light += T * (1.0 - a) * lit;                               // the light this slice sends, times what gets out
            T *= a;
            if (T < 0.01) break;
        }
    }
    float haze = exp(-0.025 * t0);                                      // far clouds fade into the sky: a shortcut
    return vec4(light * haze, mix(1.0, T, haze));
}

// Faster, 4: the light from the whole sky, for the clouds' shadowed sides, is the same for every pixel,
// and smooth: 4 steps up, 2 toward the sun each, instead of 16 and 8.
vec3 skyAbove(vec3 ro, vec3 sun) {
    vec3 rd = vec3(0.0, 1.0, 0.0);
    float ds = sphere(ro, rd, RA).y / 4.0, mu = dot(rd, sun);
    vec2 depth = vec2(0.0);
    vec3 sumR = vec3(0.0), sumM = vec3(0.0);
    for (int i = 0; i < 4; i++) {
        vec3 p = ro + rd * ds * (float(i) + 0.5);
        vec2 d = densities(p) * ds;
        depth += d;
        vec3 light = vec3(0.0);
        if (sphere(p, sun, RE).x <= 0.0) {
            float len = sphere(p, sun, RA).y, st = len / 2.0;
            vec2 dd = (densities(p + sun * st * 0.5) + densities(p + sun * st * 1.5)) * st;
            light = extinction(dd);
        }
        light *= extinction(depth);
        sumR += light * d.x; sumM += light * d.y;
    }
    return 20.0 * (sumR * BR * rayleighPhase(mu) + sumM * BM * hgPhase(mu, 0.76));
}
// Faster, 6: the haze in front of the ridge: a path of at most 12 km, smooth across the screen: 4 steps
// of 2 toward the sun, instead of 16 of 8.
vec3 hazeAhead(vec3 ro, vec3 rd, vec3 sun) {
    vec2 g = sphere(ro, rd, RE);
    float tEnd = g.x > 0.0 ? min(12.0, g.x) : 12.0;          // up to 12 km, or the ground if nearer
    float ds = tEnd / 4.0, mu = dot(rd, sun);
    vec2 depth = vec2(0.0);
    vec3 sumR = vec3(0.0), sumM = vec3(0.0);
    for (int i = 0; i < 4; i++) {
        vec3 p = ro + rd * ds * (float(i) + 0.5);
        vec2 d = densities(p) * ds;
        depth += d;
        vec3 light = vec3(0.0);
        if (sphere(p, sun, RE).x <= 0.0) {
            float st = sphere(p, sun, RA).y / 2.0;
            light = extinction((densities(p + sun * st * 0.5) + densities(p + sun * st * 1.5)) * st);
        }
        light *= extinction(depth);
        sumR += light * d.x; sumM += light * d.y;
    }
    return 20.0 * (sumR * BR * rayleighPhase(mu) + sumM * BM * hgPhase(mu, 0.76));
}
// ---- Stars, fixed to the sky, which turns around the pole
float stars(vec3 d) {
    vec2 sph = vec2(atan(d.z, d.x), asin(clamp(d.y, -1.0, 1.0)));
    vec2 cell = floor(sph * vec2(60.0, 60.0));
    float s = 0.0;
    for (int j = -1; j <= 1; j++)
        for (int i = -1; i <= 1; i++) {
            vec2 c = cell + vec2(i, j);
            float h = hash(vec3(c, 3.0));
            if (h > 0.12) continue;                                     // about one cell in eight has a star
            vec2 at = (c + 0.5 + 0.4 * vec2(hash(vec3(c, 7.0)) - 0.5, hash(vec3(c, 11.0)) - 0.5)) / 60.0;
            vec3 dir = vec3(cos(at.y) * cos(at.x), sin(at.y), cos(at.y) * sin(at.x));
            s += pow(h / 0.12, 3.0) * exp(-pow(acos(clamp(dot(d, dir), -1.0, 1.0)) / 0.0018, 2.0));
        }
    return s;
}

const float LAT = radians(45.0);
const vec3 WEST = vec3(-1.0, 0.0, 0.0);                     // x east, y up, z south
const vec3 POLE = vec3(0.0, sin(LAT), -cos(LAT));
const vec3 NOON = vec3(0.0, cos(LAT), sin(LAT));            // where the celestial equator crosses the south

vec3 rotateAround(vec3 v, vec3 k, float a) { return v * cos(a) + cross(k, v) * sin(a) + k * dot(k, v) * (1.0 - cos(a)); }
float ridge(float x) {                                       // a far ridge, as a height above the horizon (radians)
    return 0.012 + 0.018 * (0.5 * noise(vec3(x * 4.0, 0.0, 0.0)) + 0.5 * noise(vec3(x * 11.0, 1.0, 0.0)));
}

uniform sampler2D half_;         // KodeLife: a Previous Render Pass parameter pointed at the pass 4_half

// Chapter 21's day, made about ten times faster. This full-size pass draws only what needs sharpness:
// the ridge, the sun's disc and the stars; the rest comes from the half-size pass, blended between its
// four nearest pixels.
vec4 halfAt(vec2 frag) {                                     // bilinear, by hand: any filter setting works
    vec2 size = vec2(textureSize(half_, 0));
    vec2 p = frag * size / resolution - 0.5;
    ivec2 i = ivec2(floor(p)); vec2 w = p - floor(p);
    ivec2 hi = ivec2(size) - 1;
    vec4 a = texelFetch(half_, clamp(i, ivec2(0), hi), 0), b = texelFetch(half_, clamp(i + ivec2(1, 0), ivec2(0), hi), 0);
    vec4 c = texelFetch(half_, clamp(i + ivec2(0, 1), ivec2(0), hi), 0), d = texelFetch(half_, clamp(i + ivec2(1, 1), ivec2(0), hi), 0);
    return mix(mix(a, b, w.x), mix(c, d, w.x), w.y);
}
void main(void) {
    float hourAngle = 6.2831853 * (time / 72.0) - 1.75;
    vec3 sun = cos(hourAngle) * NOON + sin(hourAngle) * WEST;
    float yaw = -0.6 * sin(hourAngle) * 1.5708;
    vec3 f = normalize(vec3(sin(yaw), 0.0, cos(yaw))), r = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u = cross(r, f);
    vec2 q = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 rd = normalize(1.3 * f + q.x * r + (q.y + 0.45) * u);
    vec3 roA = vec3(0.0, RE + 0.2, 0.0);
    float azimuth = atan(rd.x, rd.z);
    vec3 col;
    if (rd.y >= ridge(azimuth)) {
        vec4 h = halfAt(gl_FragCoord.xy);
        col = h.rgb;
        float disc = smoothstep(0.99996, 0.99999, dot(rd, sun));
        float st = 0.0;                                       // stars only when they can show
        if (sun.y < 0.15) st = stars(rotateAround(rd, POLE, -hourAngle));
        if (disc > 0.0 || st > 0.0) {                         // only there: the air's transmittance along the ray
            vec2 a = sphere(roA, rd, RA);
            float ds = a.y / 16.0;
            vec2 depth = vec2(0.0);
            for (int i = 0; i < 16; i++) depth += densities(roA + rd * ds * (float(i) + 0.5)) * ds;
            vec3 T = extinction(depth) * h.a;
            col += disc * 60.0 * T + vec3(0.9, 0.95, 1.0) * st * 0.01 * T;
        }
    } else {                                                  // the ground, up to the ridge
        vec3 sunAtEye = sunlight(roA, sun), ambient = skyAbove(roA, sun);
        col = vec3(0.012, 0.018, 0.01) * (20.0 * sunAtEye * max(sun.y, 0.0) + ambient * 0.5) + vec3(0.0002);
        col += hazeAhead(roA, rd, sun) * 0.25;
    }
    float exposure = mix(1.0, 40.0, smoothstep(0.05, -0.2, sun.y));
    col = 1.0 - exp(-col * exposure);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
