#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// How much light water reflects, from looking straight down (0 degrees) to grazing (90 degrees).
// Blue: Fresnel's exact formula, for light of all polarizations mixed. Orange: Schlick's shortcut.
const float N1 = 1.0, N2 = 1.33;
float fresnelExact(float ci) {
    float st = N1 / N2 * sqrt(max(1.0 - ci * ci, 0.0));        // Snell: sin of the refracted angle
    if (st >= 1.0) return 1.0;
    float ct = sqrt(1.0 - st * st);
    float rs = (N1 * ci - N2 * ct) / (N1 * ci + N2 * ct);
    float rp = (N1 * ct - N2 * ci) / (N1 * ct + N2 * ci);
    return 0.5 * (rs * rs + rp * rp);
}
float schlick(float ci) {
    float r0 = (N1 - N2) / (N1 + N2); r0 *= r0;
    return r0 + (1.0 - r0) * pow(1.0 - ci, 5.0);
}
void main(void) {
    vec2 uv = (gl_FragCoord.xy - 0.08 * resolution) / (0.84 * resolution);
    vec3 col = vec3(0.97, 0.96, 0.93);
    float px = 1.0 / (0.84 * resolution.y);
    if (all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)))) {
        float ang = uv.x * 1.5707963, ci = cos(ang);
        float slopeE = 0.0, slopeS = 0.0;                      // to draw lines of even width
        float e = 1e-3;
        float fe = fresnelExact(ci), fs = schlick(ci);
        slopeE = (fresnelExact(cos(ang + e)) - fe) / e * 1.5707963 * resolution.y / resolution.x;
        slopeS = (schlick(cos(ang + e)) - fs) / e * 1.5707963 * resolution.y / resolution.x;
        vec2 g = abs(fract(uv * vec2(9.0, 10.0) + 0.5) - 0.5) / vec2(9.0, 10.0) * 0.84 * resolution;   // pixels to a grid line
        col = mix(col, vec3(0.86), step(min(g.x, g.y), 0.6));                                          // every 10 degrees, every 10%
        col = mix(col, vec3(0.2, 0.35, 0.8), smoothstep(2.5 * px, 1.0 * px, abs(uv.y - fe) / sqrt(1.0 + slopeE * slopeE)));
        col = mix(col, vec3(0.95, 0.5, 0.15), smoothstep(2.0 * px, 0.5 * px, abs(uv.y - fs) / sqrt(1.0 + slopeS * slopeS)));
        float mark = 0.5 + 0.5 * sin(0.5 * time);               // a moving marker on the angle axis
        col = mix(col, vec3(0.3), step(abs(uv.x - mark) * 0.84 * resolution.x, 1.0));
    }
    fragColor = vec4(col, 1.0);
}
