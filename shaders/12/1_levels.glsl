#version 410
uniform float time;
uniform vec2 resolution;
in vec3 g_pos;
in vec3 g_normal;
in vec3 g_bary;
out vec4 fragColor;

void main(void) {
    vec3 d = g_bary / fwidth(g_bary);                         // distance to each edge, in pixels
    float line = 1.0 - smoothstep(0.5, 1.5, min(min(d.x, d.y), d.z));
    vec3 col = mix(vec3(0.15, 0.3, 0.6), vec3(1.0), line);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
