#version 410
uniform float time;
uniform vec2 resolution;
in vec3 g_color;
out vec4 fragColor;

void main(void) {
    fragColor = vec4(pow(g_color, vec3(1.0 / 2.2)), 1.0);
}
