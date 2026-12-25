#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// two random numbers in [0, 1) for each cell of side 1
vec2 hash22(vec2 p) {
    highp uvec2 v = uvec2(ivec2(floor(p)));
    for (int i = 0; i < 3; i++) {
        v.x += v.y * 1664525u + 1013904223u;
        v.y += v.x * 1664525u;
        v ^= v >> 16u;
    }
    return vec2(v >> 8u) / 16777216.0;   // 24 bits, over 2^24
}
float hash21(vec2 p) { return hash22(p).x; }

// the slope at corner c, seen from the point c + v
float corner(vec2 c, vec2 v) {
    float a = 6.2831853 * hash21(c);
    return dot(vec2(cos(a), sin(a)), v);
}
// gradient noise, between -1 and 1, equal to 0 at every corner
float noise(vec2 p) {
    vec2 c = floor(p), f = p - c;
    vec2 s = f * f * (3.0 - 2.0 * f);
    vec2 X = vec2(1.0, 0.0), Y = vec2(0.0, 1.0);
    vec2 D = vec2(1.0, 1.0);
    float low  = mix(corner(c, f),         corner(c + X, f - X), s.x);
    float high = mix(corner(c + Y, f - Y), corner(c + D, f - D), s.x);
    return 1.4142135 * mix(low, high, s.y);
}

// six octaves: each one twice as fine and half as strong
float fbm(vec2 p) {
    float sum = 0.0, a = 0.5;
    for (int k = 0; k < 6; k++) {
        sum += a * noise(p);
        p = mat2(1.6, 1.2, -1.2, 1.6) * p + 7.3;  // turn, zoom by 2
        a *= 0.5;
    }
    return sum;
}

const vec3 SUN = normalize(vec3(-0.42, 0.20, -0.85));
const float ZOOM = 2.1;
const float FAR = 140.0;     // beyond this, call it sky
const float TOP = 13.5;      // no summit is higher than this
const float STEP = 0.4;      // smaller is safer and slower
const int STEPS = 400, COARSE = 6, FINE = 11;

// the middle of the lake: x as a function of z
float bend(float z) {
    return 3.0 * sin(1.0 - 0.047 * z) - 5.0 * sin(0.11 * z);
}
float height(vec2 p, int octaves) {
    vec2 q = p / vec2(11.0, -11.0) + 3.0;
    float sum = 0.0, a = 0.5;
    for (int k = 0; k < octaves; k++) {
        float n = noise(q);
        if (k == 1 || k == 2) n = 0.4 - 1.4 * abs(n);       // crests
        if (k > 0) n *= clamp(0.35 + 1.6 * sum, 0.1, 1.0);  // calm
        sum += a * n;
        q = mat2(1.6, 1.2, -1.2, 1.6) * q + 7.3;
        a *= 0.5;
    }
    float wild = smoothstep(2.0, 20.0, abs(p.x - bend(p.y)));
    return wild * (4.0 + 14.0 * sum) + 0.35 * sum - 0.5;
}
// one tree per cell: a cone with a random place and a random size
const float CELL = 0.11, TALL = 0.24;
float tree(vec3 p) {
    vec2 c = floor(p.xz / CELL), r = hash22(c);
    float size = TALL * (0.45 + 0.55 * hash21(c + 1000.0));
    vec2 foot = CELL * (c + 0.35 + 0.3 * r);
    float y = height(foot, COARSE);
    float wood = noise(0.35 * foot + 5.0) + 0.5 * r.x;
    if (y < 0.06 || y > 2.6 + r.y || wood < 0.05) return CELL;
    vec2 q = vec2(length(p.xz - foot), p.y - y - size);
    return dot(q, normalize(vec2(size, 0.035)));            // cone
}
float map(vec3 p) {
    float gap = p.y - height(p.xz, COARSE);
    if (gap > TALL || p.y > 4.0) return max(gap - TALL, 0.02);
    // between the trunks: never jump over the next cell
    return min(gap, min(tree(p), 0.3 * CELL) / STEP);
}

float march(vec3 ro, vec3 rd) {
    float t = 0.05;
    for (int i = 0; i < STEPS; i++) {
        vec3 p = ro + t * rd;
        if (p.y > TOP && rd.y > 0.0) return FAR + 1.0;
        float gap = map(p);
        if (gap < 0.0007 * t || t > FAR) break;
        t += STEP * gap;
    }
    return t;
}

vec3 normalAt(vec3 p, float e) {
    vec2 x = vec2(e, 0.0), z = vec2(0.0, e);
    float dx = height(p.xz + x, FINE) - height(p.xz - x, FINE);
    float dz = height(p.xz + z, FINE) - height(p.xz - z, FINE);
    return normalize(vec3(-dx, 2.0 * e, -dz));
}
// how much of the sun does p see? 0 is none of it, 1 is all of it
float shadow(vec3 p, vec3 sun) {
    float seen = 1.0, t = 0.05;
    for (int i = 0; i < 60; i++) {
        vec3 q = p + t * sun;
        float gap = map(q);
        seen = min(seen, 14.0 * gap / t);
        if (seen < 0.0 || q.y > TOP) break;
        t += clamp(0.6 * gap, 0.05, 1.5);
    }
    return smoothstep(0.0, 1.0, seen);
}

vec3 land(vec3 p, float t) {
    float up = p.y - height(p.xz, COARSE);    // above the ground
    p.y -= min(up, 0.0);
    vec3 n = normalAt(p, 0.003 + 0.0007 * t);
    bool leaf = up > 0.01 + 0.001 * t && tree(p) < 0.01 + 0.001 * t;
    vec2 c = floor(p.xz / CELL);
    vec2 foot = CELL * (c + 0.35 + 0.3 * hash22(c));
    if (leaf) n = normalize(vec3(p.x - foot.x, 0.02, p.z - foot.y));
    float v = noise(3.0 * p.xz) + 0.6 * noise(11.0 * p.xz)
            + 0.4 * noise(31.0 * p.xz);
    float flatness = n.y + 0.1 * v;           // about 1 on flat ground

    vec3 col = vec3(0.20, 0.17, 0.15) + 0.04 * v;           // rock
    float grass = smoothstep(0.55, 0.75, flatness)
                * (1.0 - smoothstep(2.0, 4.0, p.y));
    float snow = smoothstep(0.50, 0.75, flatness)
               * smoothstep(3.6, 5.0, p.y + v);
    col = mix(col, vec3(0.055, 0.070, 0.030), grass);
    col = mix(col, vec3(0.80, 0.85, 0.95), snow);

    if (leaf) col = vec3(0.020, 0.040, 0.022) * (0.4 + 3.0 * up / TALL);

    float sun = max(dot(n, SUN), 0.0) * shadow(p + 0.01 * n, SUN);
    vec3 blue = vec3(0.20, 0.32, 0.58) * (0.5 + 0.5 * n.y);
    return col * (sun * vec3(4.6, 2.7, 1.35) + blue);
}

vec3 sky(vec3 rd) {
    float up = max(rd.y, 0.0), s = max(dot(rd, SUN), 0.0);
    vec3 col = mix(vec3(0.80, 0.42, 0.26), vec3(0.03, 0.09, 0.27),
                   1.0 - exp(-4.0 * up));
    float d = fbm(0.7 * vec2(rd.x, -rd.z) / (up + 0.12) + 0.01 * time);
    float cloud = smoothstep(0.0, 0.5, d) * smoothstep(0.02, 0.2, up);
    col = mix(col, vec3(1.0, 0.55, 0.42), 0.6 * cloud);
    col += vec3(1.0, 0.45, 0.15) * (0.25 * pow(s, 8.0)
         + 0.5 * pow(s, 64.0) + pow(s, 1000.0));            // glow
    return col + 6.0 * smoothstep(0.9997, 0.99985, s);      // disc
}
// what is left of a color after t units of misty air
vec3 mist(vec3 col, vec3 ro, vec3 rd, float t) {
    const float THICK = 0.45;                 // of the layer of mist
    float k = (abs(rd.y) < 0.001 ? 0.001 : rd.y) / THICK;
    float low = 0.14 * exp(-ro.y / THICK) * (1.0 - exp(-k * t)) / k;
    vec2 end = (ro + t * rd).xz;
    low *= max(0.7 + 2.2 * fbm(0.12 * end + 0.03 * time), 0.0);

    float s = pow(max(dot(rd, SUN), 0.0), 20.0);
    vec3 air = mix(vec3(0.17, 0.25, 0.42), vec3(1.2, 0.58, 0.26), s);
    return mix(air, col, exp(-low - 0.0001 * t * t));
}
// what a ray sees: the land or the sky
vec3 look(vec3 ro, vec3 rd) {
    float t = march(ro, rd);
    if (t > FAR) return sky(rd);
    return mist(land(ro + t * rd, t), ro, rd, t);
}
vec3 water(vec3 p, vec3 rd) {
    vec2 w = p.xz * vec2(2.0, 4.0);
    vec3 n = normalize(vec3(0.03 * fbm(w + 0.4 * time), 1.0,
                            0.05 * fbm(w + 40.0 - 0.3 * time)));
    float depth = max(-height(p.xz, COARSE), 0.0);
    vec3 deep = vec3(0.005, 0.035, 0.045), bed = vec3(0.10, 0.12, 0.08);
    vec3 col = mix(deep, bed, exp(-4.0 * depth));

    vec3 r = reflect(rd, n);
    r.y = abs(r.y);
    float F = 0.02 + 0.98 * pow(1.0 - max(dot(n, -rd), 0.0), 5.0);
    return mix(col, look(p, r), F);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float z = -180.0 - 0.6 * time;       // drift along the lake
    vec3 ro = vec3(bend(z), 1.1, z);
    vec3 at = vec3(bend(z - 14.0), 2.5, z - 14.0);
    vec3 forward = normalize(at - ro);
    vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(right, forward);
    vec3 rd = normalize(p.x * right + p.y * up + ZOOM * forward);

    // the water, the land or the sky: the first one wins
    float t = march(ro, rd), w = rd.y < 0.0 ? -ro.y / rd.y : 2.0 * FAR;
    vec3 col = sky(rd);
    if (w < t) col = mist(water(ro + w * rd, rd), ro, rd, w);
    else if (t < FAR) col = mist(land(ro + t * rd, t), ro, rd, t);

    col = pow(1.0 - exp(-1.6 * col), vec3(1.0 / 2.2));  // film
    col = col * col * (3.0 - 2.0 * col);                // contrast
    fragColor = vec4(col, 1.0);
}
