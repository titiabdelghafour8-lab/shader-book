#version 410
uniform float time;
uniform vec2 resolution;
in vec3 g_pos;
in vec3 g_normal;
in vec3 g_bary;
out vec4 fragColor;

void main(void) {
    vec3 n = normalize(g_normal);
    vec3 d = g_bary / fwidth(g_bary);
    float line = 1.0 - smoothstep(0.5, 1.5, min(min(d.x, d.y), d.z));
    vec3 col = vec3(0.3, 0.55, 0.9) * (0.1 + 0.9 * max(dot(n, normalize(vec3(0.5, 0.7, 0.6))), 0.0));
    col = mix(col, vec3(1.0), 0.6 * line);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
