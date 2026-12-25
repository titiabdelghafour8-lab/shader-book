#version 150
uniform float time;
uniform vec2 resolution;
in vec3 v_normal;
in vec3 v_local;
flat in int v_part;
out vec4 fragColor;

void main(void) {
    vec3 n = normalize(v_normal);
    float sun = max(dot(n, normalize(vec3(0.5, 0.7, 0.6))), 0.0);
    vec3 base = vec3(0.85);
    if (v_part == 0) base = v_local.x > 0.0 ? vec3(0.95, 0.5, 0.2) : vec3(0.2, 0.45, 0.9);   // two halves
    if (v_part == 2) base = vec3(1.0, 0.85, 0.3);
    vec3 col = base * (0.1 + 0.9 * sun);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
