#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// Smooth 3D noise: random values at the corners of a grid of unit cubes, blended smoothly between them.
float hash3(vec3 i) {
    uvec3 u = uvec3(ivec3(i) + 32768);
    uint h = u.x * 73856093u ^ u.y * 19349663u ^ u.z * 83492791u;
    h = (h ^ (h >> 13u)) * 1274126177u;
    return float(h ^ (h >> 16u)) / 4294967295.0;
}
float smoothNoise(vec3 p) {
    vec3 i = floor(p), f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
               mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float dissolveNoise(vec3 p) { return 0.65 * smoothNoise(3.0 * p) + 0.35 * smoothNoise(7.0 * p + 11.0); }

// Medium: 3_water with foam on the wave crests as well as at the shore.
// uses noise.part
// Water, as a game draws it: the same terms as the Godot shader water.gdshader, computed here with rays
// instead of meshes, so that KodeLife shows it in one pass. The water surface is y = waves(x, z); under
// it, a sandy floor sinks away from a beach on the right.
float waves(vec2 p, float t) {                                   // three sine waves, different directions
    return 0.06 * sin(dot(p, vec2(0.8, 0.6)) * 3.0 + 1.6 * t)
         + 0.04 * sin(dot(p, vec2(-0.5, 0.86)) * 5.0 + 2.1 * t)
         + 0.02 * sin(dot(p, vec2(0.95, -0.3)) * 9.0 + 3.0 * t);
}
vec3 waveNormal(vec2 p, float t) {                              // from the derivatives of waves
    vec2 g = 0.06 * 3.0 * cos(dot(p, vec2(0.8, 0.6)) * 3.0 + 1.6 * t) * vec2(0.8, 0.6)
           + 0.04 * 5.0 * cos(dot(p, vec2(-0.5, 0.86)) * 5.0 + 2.1 * t) * vec2(-0.5, 0.86)
           + 0.02 * 9.0 * cos(dot(p, vec2(0.95, -0.3)) * 9.0 + 3.0 * t) * vec2(0.95, -0.3);
    return normalize(vec3(-g.x, 1.0, -g.y));
}
float floorY(vec2 p) { return -1.2 + 0.45 * p.x + 0.08 * sin(2.0 * p.y) + 0.05 * sin(3.0 * p.x + 1.0); }

vec3 sky(vec3 d) { return mix(vec3(0.75, 0.82, 0.9), vec3(0.3, 0.5, 0.85), clamp(d.y * 1.5, 0.0, 1.0)); }
vec3 sand(vec3 p, vec3 sun) { return vec3(0.82, 0.72, 0.52) * (0.55 + 0.45 * sun.y) * (0.94 + 0.06 * sin(5.0 * p.x + 2.0 * sin(3.0 * p.z))); }

// The first t where the ray goes below the floor (a few steps, then halving).
float hitFloor(vec3 ro, vec3 rd) {
    float t = 0.0, dt = 0.05;
    for (int i = 0; i < 200; i++) { if ((ro + t * rd).y < floorY((ro + t * rd).xz)) break; t += dt; dt *= 1.02; }
    float a = t - dt / 1.02, b = t;
    for (int i = 0; i < 20; i++) { float m = 0.5 * (a + b); if ((ro + m * rd).y < floorY((ro + m * rd).xz)) b = m; else a = m; }
    return b;
}
float hitWater(vec3 ro, vec3 rd, float t) {                     // the wavy surface, near the plane y = 0
    float a = (0.15 - ro.y) / rd.y, b = (-0.15 - ro.y) / rd.y;
    for (int i = 0; i < 24; i++) { float m = 0.5 * (a + b); vec3 p = ro + m * rd; if (p.y < waves(p.xz, t)) b = m; else a = m; }
    return b;
}

void main(void) {
    vec2 uv = (gl_FragCoord.xy - 0.5 * resolution) / resolution.y;
    vec3 ro = vec3(-0.5, 1.3, 3.2), ta = vec3(0.4, -0.2, 0.0);
    vec3 fw = normalize(ta - ro), rt = normalize(cross(fw, vec3(0, 1, 0))), up = cross(rt, fw);
    vec3 rd = normalize(fw + uv.x * rt + uv.y * up);
    vec3 sun = normalize(vec3(0.6, 0.5, -0.6));
    float tFloor = hitFloor(ro, rd);
    vec3 col;
    if (rd.y >= 0.0 && tFloor > 50.0) col = sky(rd);
    else {
        float tWater = rd.y < 0.0 ? hitWater(ro, rd, time) : 1e9;
        vec3 pf = ro + tFloor * rd;
        if (tWater > tFloor) col = sand(pf, sun);              // dry beach: the floor is in front of the water
        else {
            vec3 pw = ro + tWater * rd, n = waveNormal(pw.xz, time), v = -rd;
            // 1. What lies behind: the floor, seen through the water, shifted a little by the waves (a game
            //    shifts the screen texture by the normal; here, the floor point, along x and z).
            vec3 pb = pw + hitFloor(pw, normalize(rd + 0.2 * vec3(n.x, 0.0, n.z))) * normalize(rd + 0.2 * vec3(n.x, 0.0, n.z));
            float thick = length(pb - pw);                      // how much water the light crosses
            vec3 behind = sand(pb, sun) * exp(-vec3(1.6, 0.6, 0.45) * thick);   // red goes first
            vec3 deep = vec3(0.02, 0.18, 0.25);
            behind = mix(deep, behind, exp(-0.8 * thick));
            // 2. The mirror part, from Schlick's approximation of Fresnel: 2% facing, all at grazing angles.
            float fres = 0.02 + 0.98 * pow(1.0 - max(dot(n, v), 0.0), 5.0);
            col = mix(behind, sky(reflect(rd, n)), fres);
            col += vec3(1.0, 0.95, 0.85) * pow(max(dot(reflect(-sun, n), v), 0.0), 200.0) * 2.0;   // the sun
            // 3. Foam where the water is thin: at the shore line, broken by the waves.
            float foam = smoothstep(0.25, 0.0, thick - 0.03 * sin(20.0 * pw.z + 3.0 * time) - 0.05 * sin(7.0 * pw.z - time));
            col = mix(col, vec3(0.95), 0.85 * foam);
            // Medium: foam on the crests too, where the waves stand highest above their average, broken
            // by fine noise that changes in time, so that it reads as foam and not as white bands.
            float crest = smoothstep(0.07, 0.11, waves(pw.xz, time)) * smoothstep(0.45, 0.7, smoothNoise(vec3(14.0 * pw.xz, 0.7 * time)));
            col = mix(col, vec3(0.95), 0.8 * crest);
        }
    }
    fragColor = vec4(col, 1.0);
}
