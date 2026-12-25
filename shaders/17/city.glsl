#version 430
// Chapter 17: a building, lit by a low sun, with rows of windows; or, on the map, colored by what the
// culling decided: grey outside the view, red hidden, dark blue drawn.
in vec3 worldPos, worldNormal;
flat in uint state, which;
uniform int mapMode;
layout(location = 0) out vec4 fragColor;
layout(location = 1) out float depth;             // a copy of the depth, for the pyramid

float hash(uint n) { n = (n << 13u) ^ n; n = n * (n * n * 15731u + 789221u) + 1376312589u; return float(n & 0x7fffffffu) / 2147483647.0; }

void main(void) {
    vec3 n = normalize(worldNormal);
    vec3 sun = normalize(vec3(0.5, 0.7, 0.3));
    vec3 base = mix(vec3(0.55, 0.5, 0.45), vec3(0.75, 0.72, 0.68), hash(which));
    if (n.y < 0.5) {                               // windows on the walls
        vec2 w = vec2(dot(worldPos.xz, vec2(n.z, -n.x)) * 8.0, worldPos.y * 6.0);
        float win = step(0.3, fract(w.x)) * step(0.35, fract(w.y));
        base = mix(base, vec3(0.2, 0.25, 0.32) + 0.5 * vec3(1.0, 0.8, 0.5) * step(0.85, hash(uint(floor(w.x)) * 7919u + uint(floor(w.y)) * 104729u + which)), win);
    }
    vec3 col = base * (0.25 + 0.9 * max(dot(n, sun), 0.0) + 0.15 * n.y);
    if (mapMode == 1) col = state == 2u ? vec3(0.1, 0.2, 0.45) : (state == 1u ? vec3(0.85, 0.3, 0.2) : vec3(0.6));
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
    depth = gl_FragCoord.z;
}
