#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// Sunlight that crosses m times the air above you (m = 1: the sun overhead; m = 38: on the horizon).
// The curves: the share of red, green and blue light that gets through, e^(-m tau). Below them, the
// sun's color, at each m. The marker moves from 1 to 38 and back.
const vec3 TAU = vec3(5.8e-3, 13.5e-3, 33.1e-3) * 8.0;   // air's optical depth, straight up: beta times H

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    float m = 1.0 + 39.0 * uv.x;                          // x: air mass from 1 to 40
    vec3 T = exp(-m * TAU);
    vec3 col = vec3(0.97, 0.96, 0.93);
    float px = 1.0 / resolution.y;
    float y = (uv.y - 0.3) / 0.65;                         // the graph: y from 0 to 1 above the strip
    if (uv.y > 0.3) {
        vec3 d = abs(vec3(y) - T) * 0.65 / px;
        col = mix(col, vec3(0.85, 0.2, 0.15), smoothstep(2.5, 1.0, d.r));
        col = mix(col, vec3(0.2, 0.6, 0.25), smoothstep(2.5, 1.0, d.g));
        col = mix(col, vec3(0.2, 0.35, 0.8), smoothstep(2.5, 1.0, d.b));
    } else if (uv.y > 0.05 && uv.y < 0.25) {
        vec3 c = T / max(max(T.r, T.g), T.b);              // the sun's hue, at full brightness
        col = pow(c, vec3(1.0 / 2.2));
    }
    float mark = 1.0 + 37.0 * (0.5 - 0.5 * cos(0.4 * time));
    col = mix(col, vec3(0.2), step(abs(m - mark) * resolution.x / 39.0, 1.0) * step(0.25, uv.y));
    fragColor = vec4(col, 1.0);
}
