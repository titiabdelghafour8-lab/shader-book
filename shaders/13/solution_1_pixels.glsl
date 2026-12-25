#version 410
uniform float time;
uniform vec2 resolution;
in vec2 g_corner;
in vec3 g_color;
out vec4 fragColor;

void main(void) {
    float d = dot(g_corner, g_corner);
    if (d > 1.0) discard;                    // outside the disc
    vec3 n = vec3(g_corner, sqrt(1.0 - d)); // the disc, read as the front of a ball
    vec3 col = g_color * (0.15 + 0.85 * max(dot(n, normalize(vec3(-0.4, 0.6, 0.7))), 0.0));
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
