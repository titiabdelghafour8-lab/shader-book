#version 150
uniform float time;
uniform vec2 resolution;
in vec3 v_normal;
in vec2 v_uv;
out vec4 fragColor;

void main(void) {
    vec3 n = normalize(v_normal);            // mixing unit vectors shortens them: fix it
    float sun = max(dot(n, normalize(vec3(0.6, 0.7, 0.4))), 0.0);
    // the texture coordinates, as a globe: 24 meridians and 12 parallels
    vec2 g = abs(fract(v_uv * vec2(24.0, 12.0) + 0.5) - 0.5) / fwidth(v_uv * vec2(24.0, 12.0));
    float lines = 1.0 - smoothstep(0.5, 1.5, min(g.x, g.y));
    vec3 base = mix(vec3(0.2, 0.45, 0.8), vec3(0.95, 0.9, 0.8), lines);
    vec3 col = base * (0.08 + 0.92 * sun);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
