#version 150
uniform float time;
uniform vec2 resolution;
in vec3 v_normal;
flat in int v_part;
out vec4 fragColor;

void main(void) {
    vec3 n = normalize(v_normal);
    float sun = max(dot(n, normalize(vec3(0.4, 0.8, 0.5))), 0.0);
    vec3 base = v_part == 0 ? vec3(0.3, 0.5, 0.9) : v_part == 1 ? vec3(0.95, 0.6, 0.2)
              : v_part == 2 ? vec3(0.8, 0.8, 0.75) : vec3(0.9, 0.25, 0.2);
    vec3 col = base * (0.12 + 0.88 * sun);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
