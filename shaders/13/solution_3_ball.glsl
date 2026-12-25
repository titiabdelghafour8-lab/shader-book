#version 410
uniform float time;
uniform vec2 resolution;
in vec3 g_pos;
in vec3 g_normal;
in float g_height;
out vec4 fragColor;

void main(void) {
    vec3 l = normalize(vec3(-0.6, 0.55, 0.5));    // the sun, behind us and to the left
    vec3 n = normalize(g_normal);
    if (!gl_FrontFacing) n = -n;
    vec3 col;
    if (g_height > 1.5) {                    // the ball
        col = vec3(0.8, 0.15, 0.1) * (0.2 + 0.8 * max(dot(n, l), 0.0));
    } else if (g_height < 0.0) {
        col = vec3(0.07, 0.06, 0.03) * (0.3 + 0.7 * max(dot(n, l), 0.0));
    } else {
        // a blade is thin: light comes through it from behind, too
        float through = 0.35 * max(dot(-n, l), 0.0);
        vec3 green = mix(vec3(0.05, 0.12, 0.02), vec3(0.45, 0.75, 0.15), g_height);
        col = green * (0.25 + 0.9 * max(dot(n, l), 0.0) + through) * (0.4 + 0.6 * g_height);
    }
    float d = length(g_pos - vec3(0.0, 2.2, 9.0));
    col = mix(col, vec3(0.5, 0.68, 0.9), 1.0 - exp(-0.02 * d));
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
