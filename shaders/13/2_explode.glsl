#version 410
uniform float time;
uniform vec2 resolution;
in vec3 g_normal;
in float g_heat;
out vec4 fragColor;

void main(void) {
    vec3 n = normalize(g_normal);
    if (!gl_FrontFacing) n = -n;
    vec3 col = vec3(0.6, 0.62, 0.66) * (0.12 + 0.88 * max(dot(n, normalize(vec3(0.4, 0.8, 0.5))), 0.0));
    col += g_heat * vec3(3.0, 1.0, 0.2);    // hot at first
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
