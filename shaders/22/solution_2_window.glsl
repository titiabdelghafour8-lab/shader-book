#version 150
uniform float time;
uniform vec2 resolution;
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

// Solution 2: lying on the floor of a big pool, 1 m deep, looking up. Light from the sky can only come down inside a
// cone of half angle asin(1 / 1.33) = 48.8 degrees: Snell's window. Outside it, the surface is a mirror
// that shows the pool itself: total internal reflection.
vec3 skyColor(vec3 d) { return mix(vec3(0.85, 0.9, 0.95), vec3(0.3, 0.5, 0.85), clamp(d.y, 0.0, 1.0)); }
vec3 tiles(vec2 p) {
    vec2 g = abs(fract(p * 6.0) - 0.5);
    return mix(vec3(0.55, 0.8, 0.88), vec3(0.92), smoothstep(0.43, 0.47, max(g.x, g.y)));
}
vec3 inside(vec3 p, vec3 r) {                         // from p, down to the floor: dim tiles
    float t = (-1.0 - p.y) / r.y;
    return 0.35 * tiles((p + t * r).xz) * exp(-t * vec3(0.45, 0.06, 0.04));
}
void main(void) {
    vec2 q = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 ro = vec3(0.0, -0.95, 0.0);
    float a = 0.2 * time;
    vec3 f = normalize(vec3(0.25 * sin(a), 1.0, 0.25 * cos(a))), r = normalize(cross(f, vec3(0.0, 0.0, 1.0))), u = cross(r, f);
    vec3 rd = normalize(0.55 * f + q.x * r + q.y * u);   // a wide lens, to see past 48.8 degrees
    vec3 col = vec3(0.02, 0.05, 0.07);
    if (rd.y > 0.0) {
        float t = -ro.y / rd.y;
        for (int i = 0; i < 4; i++) t = (waterHeight((ro + t * rd).xz, time) - ro.y) / rd.y;
        vec3 p = ro + t * rd;
        {
            vec2 s = waterSlope(p.xz, time);
            vec3 n = normalize(vec3(s.x, -1.0, s.y));        // the surface's normal, seen from below
            vec3 out_ = refract(rd, n, 1.33);                // from water into air
            if (dot(out_, out_) > 0.0) col = skyColor(out_) * (1.0 - (0.02 + 0.98 * pow(1.0 - dot(-rd, n), 5.0)));
            else col = inside(p, reflect(rd, n));             // refract gives 0: the light can't get out
            col *= exp(-t * vec3(0.45, 0.06, 0.04));
        }
    }
    col = 1.0 - exp(-1.5 * col);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
