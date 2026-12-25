#version 410
uniform float time;
uniform vec2 resolution;
in vec3 g_pos;
in vec3 g_normal;
in vec3 g_bary;
out vec4 fragColor;

void main(void) {
    vec3 n = normalize(cross(dFdx(g_pos), dFdy(g_pos)));    // each small triangle, flat
    float sun = max(dot(n, normalize(vec3(0.3, 0.8, 0.5))), 0.0);
    vec3 d = g_bary / fwidth(g_bary);
    float line = 1.0 - smoothstep(0.5, 1.5, min(min(d.x, d.y), d.z));
    vec3 col = vec3(0.3, 0.45, 0.25) * (0.15 + 0.85 * sun);
    col = mix(col, vec3(0.02), 0.6 * line);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
