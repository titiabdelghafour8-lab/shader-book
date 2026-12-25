#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D caustics;       // the pass 4_caustics: light on the floor, seen from above (Previous Render Pass)
out vec4 fragColor;

// The pool's water: a few small waves. Height above rest, in meters; the pool is 2 m wide and 1 m deep.
const int NW = 5;
const vec3 WAVE[NW] = vec3[](vec3(1.8, 0.6, 0.012), vec3(-0.8, 2.2, 0.01), vec3(3.4, -1.8, 0.005),
                             vec3(-4.6, -3.2, 0.003), vec3(0.6, 5.8, 0.002));   // waves per meter in x and z, amplitude
float waterHeight(vec2 p, float t) {
    float h = 0.0;
    for (int i = 0; i < NW; i++) {
        vec2 k = 6.2831853 * WAVE[i].xy;
        h += WAVE[i].z * sin(dot(k, p) - sqrt(9.81 * length(k)) * t);   // deep water: omega^2 = g k
    }
    return h;
}
vec2 waterSlope(vec2 p, float t) {                  // the height's gradient, (dh/dx, dh/dz)
    vec2 g = vec2(0.0);
    for (int i = 0; i < NW; i++) {
        vec2 k = 6.2831853 * WAVE[i].xy;
        g += WAVE[i].z * k * cos(dot(k, p) - sqrt(9.81 * length(k)) * t);
    }
    return g;
}

// The swimming pool: 2 m wide, 1 m deep, its rim 10 cm above the water. A view ray that falls in the
// water is split by Fresnel into a reflected part (the sky) and a refracted part, which goes down to the
// tiles, lit by the caustics, and loses red on the way.
float fresnel(float cosI) { return 0.02 + 0.98 * pow(1.0 - cosI, 5.0); }   // Schlick, for water: R0 = 0.02
vec3 skyColor(vec3 d) {
    vec3 sun = normalize(vec3(0.0, 1.0, 0.0) + vec3(0.25, 0.0, -0.35));
    return mix(vec3(0.75, 0.85, 0.95), vec3(0.3, 0.5, 0.85), clamp(d.y, 0.0, 1.0)) + vec3(40.0) * pow(max(dot(d, sun), 0.0), 900.0);
}
vec3 tiles(vec2 p, vec3 base) {
    vec2 g = abs(fract(p * 6.0) - 0.5);
    return mix(base, vec3(0.92), smoothstep(0.43, 0.47, max(g.x, g.y)));   // white joints
}
vec3 caustic(vec2 xz) {
    ivec2 px = clamp(ivec2((xz * 0.5 + 0.5) * resolution), ivec2(0), ivec2(resolution) - 1);
    return texelFetch(caustics, px, 0).rgb / 0.25;          // 1 where the water is flat
}
// Inside the pool: from p, along r, to the floor or a wall. Returns the light that comes back along r.
vec3 underwater(vec3 p, vec3 r) {
    float tFloor = (-1.0 - p.y) / r.y;
    float tx = (sign(r.x) - p.x) / r.x, tz = (sign(r.z) - p.z) / r.z;
    float t = min(tFloor, min(tx, tz));
    vec3 q = p + t * r;
    vec3 col;
    if (t == tFloor) col = tiles(q.xz, vec3(0.55, 0.8, 0.88)) * (0.25 + 0.75 * caustic(q.xz));
    else col = tiles(t == tx ? q.zy : q.xy, vec3(0.55, 0.8, 0.88)) * (0.25 + 0.35 * smoothstep(-1.0, 0.0, q.y));
    return col * exp(-t * vec3(0.45, 0.06, 0.04));          // water absorbs red most: chapter 21's law
}

void main(void) {
    vec2 q = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float a = 0.15 * time;
    vec3 ro = vec3(1.35 * sin(a), 1.55, 1.35 * cos(a));
    vec3 f = normalize(vec3(0.0, -0.1, 0.0) - ro), r = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u = cross(r, f);
    vec3 rd = normalize(1.4 * f + q.x * r + q.y * u);
    vec3 col = skyColor(rd);
    float tDeck = (0.1 - ro.y) / rd.y;
    if (rd.y < 0.0) {
        vec3 d = ro + tDeck * rd;
        if (max(abs(d.x), abs(d.z)) > 1.0) {                 // the deck around the pool
            vec2 g = abs(fract(d.xz * 1.5) - 0.5);
            col = vec3(0.62, 0.55, 0.47) * (0.9 + 0.1 * step(0.47, max(g.x, g.y)));
        } else {
            float t = -ro.y / rd.y;                          // the water: first the plane y = 0, then refine
            for (int i = 0; i < 4; i++) t = (waterHeight((ro + t * rd).xz, time) - ro.y) / rd.y;
            vec3 p = ro + t * rd;
            vec3 wallHit = ro + ((sign(rd.x) - ro.x) / rd.x) * rd;
            if (max(abs(p.x), abs(p.z)) > 1.0) {             // the rim, between the deck and the water
                col = vec3(0.55, 0.8, 0.88) * 0.6;
            } else {
                vec2 s = waterSlope(p.xz, time);
                vec3 n = normalize(vec3(-s.x, 1.0, -s.y));
                float F = fresnel(max(dot(-rd, n), 0.0));
                vec3 refl = skyColor(reflect(rd, n));
                vec3 refr = underwater(p, refract(rd, n, 1.0 / 1.33));
                col = mix(refr, refl, F);
            }
        }
    }
    col = 1.0 - exp(-1.3 * col);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
