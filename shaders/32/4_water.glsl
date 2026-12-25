#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;
uniform sampler2D state;         // KodeLife: a Previous Render Pass parameter pointed at the pass 4_water_state

// Draw the water: around each particle, a soft bump; where the bumps add up past a threshold, water.
// Its color goes from deep blue (slow) to white (fast, like foam).
const int N = 196;
const vec2 BOX = vec2(0.7, 0.45);
void main(void) {
    float unit = min(resolution.x / BOX.x, resolution.y / BOX.y) * 0.95;
    vec2 p = (gl_FragCoord.xy - 0.5 * resolution) / unit + 0.5 * BOX;
    vec3 col = vec3(0.05, 0.055, 0.065);
    if (all(greaterThan(p, vec2(0.0))) && all(lessThan(p, BOX))) col = vec3(0.12, 0.13, 0.15);
    float f = 0.0, fast = 0.0;
    for (int i = 0; i < N; i++) {
        vec4 s = texelFetch(state, ivec2(i, 0), 0);
        float r2 = dot(p - s.xy, p - s.xy) / (0.035 * 0.035);
        if (r2 < 1.0) { float b = (1.0 - r2) * (1.0 - r2) * (1.0 - r2); f += b; fast += b * length(s.zw); }
    }
    float water = smoothstep(0.35, 0.45, f);
    vec3 ink = mix(vec3(0.1, 0.35, 0.8), vec3(0.85, 0.95, 1.0), clamp(fast / max(f, 1e-3) / 2.0, 0.0, 1.0));
    col = mix(col, ink * (0.8 + 0.2 * clamp(f, 0.0, 2.0)), water);
    // the box's walls
    vec2 e = abs(p - 0.5 * BOX) - 0.5 * BOX;
    col = mix(col, vec3(0.6), smoothstep(2.0 / unit, 0.0, abs(max(e.x, e.y))));
    fragColor = vec4(col, 1.0);
}
