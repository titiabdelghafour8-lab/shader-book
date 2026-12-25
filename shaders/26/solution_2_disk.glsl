#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;     // KodeLife's Previous Frame, at RGBA 32F: this shader's own last picture
out vec4 fragColor;

// random numbers: a hash of three numbers (PCG), then a float in [0, 1)
uint pcg(uint v) {
    uint s = v * 747796405u + 2891336453u;
    uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
    return (w >> 22u) ^ w;
}
float rand(int a, int b, int c) {
    return float(pcg(uint(a) ^ pcg(uint(b) ^ pcg(uint(c)))) >> 8u) / 16777216.0;
}

// Medium: a round lamp, bigger and lower than the square one. Both halves pick random points on it.
// Left: radius r = R u and angle 2 pi v, weighted as if the points were spread evenly.
// Right: r = R sqrt(u), which spreads them evenly. The two small disks show 400 points of each kind.
const int PER_FRAME = 4;
const int FRAMES = 1200;
const vec3 LAMP = vec3(0.0, 2.4, 0.0);            // the center of a disk, facing down
const float RADIUS = 1.2;
const vec3 LE = vec3(3.0, 2.85, 2.5);             // its radiance

vec4 spheres[3] = vec4[3](vec4(-1.1, 0.5, 0.0, 0.5), vec4(0.3, 0.8, -0.3, 0.8), vec4(1.5, 0.3, 0.6, 0.3));
vec3 albedo(int i) { return i == 0 ? vec3(0.8, 0.3, 0.2) : i == 1 ? vec3(0.75) : i == 2 ? vec3(0.2, 0.4, 0.8) : vec3(0.7, 0.68, 0.62); }

// nearest hit: t, and which object (3: the floor y = 0); t = -1 for none
vec2 hit(vec3 o, vec3 d) {
    vec2 best = vec2(-1.0, -1.0);
    for (int i = 0; i < 3; i++) {
        vec3 oc = o - spheres[i].xyz;
        float b = dot(oc, d), c = dot(oc, oc) - spheres[i].w * spheres[i].w, h = b * b - c;
        if (h < 0.0) continue;
        float t = -b - sqrt(h);
        if (t > 1e-4 && (best.x < 0.0 || t < best.x)) best = vec2(t, float(i));
    }
    if (d.y < 0.0) { float t = -o.y / d.y; if (t > 1e-4 && (best.x < 0.0 || t < best.x)) best = vec2(t, 3.0); }
    return best;
}
bool blocked(vec3 o, vec3 d, float dist) {
    for (int i = 0; i < 3; i++) {
        vec3 oc = o - spheres[i].xyz;
        float b = dot(oc, d), c = dot(oc, oc) - spheres[i].w * spheres[i].w, h = b * b - c;
        if (h < 0.0) continue;
        float t = -b - sqrt(h);
        if (t > 1e-4 && t < dist) return true;
    }
    return false;
}
void main(void) {
    ivec2 px = ivec2(gl_FragCoord.xy);
    vec4 old = texelFetch(prevFrame, px, 0);
    int f = int(old.a);                               // frames done so far, kept in alpha
    if (f >= FRAMES) f = 0;
    vec2 q = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 ro = vec3(0.0, 2.2, 5.5);
    vec3 fw = normalize(vec3(0.0, 0.5, 0.0) - ro), r = normalize(cross(fw, vec3(0.0, 1.0, 0.0))), u = cross(r, fw);
    vec3 rd = normalize(1.8 * fw + q.x * r + q.y * u);
    bool even = gl_FragCoord.x > 0.5 * resolution.x;
    vec2 h = hit(ro, rd);
    vec3 sum = vec3(0.0);
    if (h.x < 0.0) sum = vec3(0.0);
    else {
        vec3 p = ro + h.x * rd;
        int obj = int(h.y);
        vec3 n = obj == 3 ? vec3(0.0, 1.0, 0.0) : normalize(p - spheres[obj].xyz);
        for (int k = 0; k < PER_FRAME; k++) {
            int i = f * PER_FRAME + k;
            vec2 e = vec2(rand(px.x, px.y * 4096 + i, 0), rand(px.x, px.y * 4096 + i, 1));
            float rr = RADIUS * (even ? sqrt(e.x) : e.x), a = 6.2831853 * e.y;
            vec3 y = LAMP + vec3(rr * cos(a), 0.0, rr * sin(a));             // a point on the lamp
            vec3 l = y - p;
            float dist = length(l);
            l /= dist;
            float cs = dot(n, l), cl = l.y;                        // the lamp faces down: its normal is -y
            if (cs <= 0.0 || cl <= 0.0 || blocked(p + 1e-3 * n, l, dist)) continue;
            // the rendering equation's integral over the lamp, one point: f * L * cos * cos / r^2 / p
            sum += albedo(obj) / 3.14159265 * LE * cs * cl / (dist * dist) * (3.14159265 * RADIUS * RADIUS);   // 1 / p = the area
        }
        sum /= float(PER_FRAME);
    }
    // the running average, in linear light; stored with the display's gamma so the picture shows it
    vec3 avg = f == 0 ? sum : mix(pow(old.rgb, vec3(2.2)), sum, 1.0 / float(f + 1));
    vec3 col = pow(avg, vec3(1.0 / 2.2));
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.0) col = vec3(1.0);   // the divider, not averaged
    // the two disks of points, drawn fresh every frame
    float ds = 0.12 * resolution.y;
    for (int side = 0; side < 2; side++) {
        vec2 c = vec2(side == 0 ? 0.04 * resolution.y + ds : resolution.x - 0.04 * resolution.y - ds, resolution.y - 0.04 * resolution.y - ds);
        vec2 d = (gl_FragCoord.xy - c) / ds;
        if (length(d) > 1.05) continue;
        col = length(d) < 1.0 ? vec3(0.12) : vec3(0.5);
        for (int k = 0; k < 400; k++) {
            float u = rand(k, 1, 9), v = rand(k, 2, 9);
            float rr = side == 0 ? u : sqrt(u), a = 6.2831853 * v;
            float dist = length(d - rr * vec2(cos(a), sin(a))) * ds;
            col = mix(col, vec3(1.0, 0.9, 0.6), 1.0 - clamp(dist - 0.6, 0.0, 1.0));
        }
    }
    fragColor = vec4(col, float(f + 1));
}
