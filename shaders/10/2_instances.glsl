#version 150
uniform float time;
uniform vec2 resolution;
in vec3 v_normal;
flat in int v_row;
out vec4 fragColor;

void main(void) {
    vec3 n = normalize(v_normal);
    vec3 l = normalize(vec3(0.5, 0.6, 0.6));
    vec3 h = normalize(l + vec3(0.0, 0.0, 1.0));            // halfway to the camera: a highlight
    vec3 base = v_row == 0 ? vec3(0.9, 0.45, 0.2) : vec3(0.3, 0.55, 0.95);
    vec3 col = base * (0.06 + 0.9 * max(dot(n, l), 0.0)) + 0.4 * pow(max(dot(n, h), 0.0), 60.0);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
