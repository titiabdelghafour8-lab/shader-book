#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;
out vec4 fragColor;

const float SIZE = 6.0;                      // pixels per cell
const float SPEED = 12.0;                    // generations per second

float hash21(vec2 p) {
    highp uvec2 v = uvec2(ivec2(floor(p)));
    for (int i = 0; i < 3; i++) {
        v.x += v.y * 1664525u + 1013904223u;
        v.y += v.x * 1664525u;
        v ^= v >> 16u;
    }
    return float(v.x >> 8u) / 16777216.0;
}
vec4 before(vec2 cell, vec2 n) {             // the world is a torus
    return texture(prevFrame, (mod(cell, n) + 0.5) * SIZE / resolution);
}

void main(void) {
    vec2 n = floor(resolution / SIZE);       // cells in the world
    vec2 cell = floor(gl_FragCoord.xy / SIZE);
    vec4 old = before(cell, n);
    float alive = step(0.5, old.r);          // red: 0.9 or 0, plus tick
    float tick = 0.04 * mod(floor(SPEED * time), 2.0);

    if (time < 0.1) {                      // the seed: dice in a mirror
        vec2 m = abs(cell - floor(0.5 * n));
        m = vec2(max(m.x, m.y), min(m.x, m.y));
        alive = step(hash21(m + 10.0), 0.35) * step(m.x, 30.0);
        old = vec4(0.9 * alive + tick, 0.3 * alive, 0.0, 1.0);
    } else if (abs(old.r - 0.9 * alive - tick) > 0.02) {   // step
        float sum = -alive;
        for (int j = -1; j <= 1; j++)
            for (int i = -1; i <= 1; i++)
                sum += step(0.5, before(cell + vec2(i, j), n).r);
        bool next = sum == 3.0 || (sum == 2.0 && alive == 1.0);
        old.g = next ? min(old.g + 0.15, 0.9) : 0.35 * old.b;
        old.b = next ? 0.5 : 0.95 * old.b;
        old.r = (next ? 0.9 : 0.0) + tick;
    }
    fragColor = vec4(old.rgb, 1.0);
}
