#version 410
uniform float time;
uniform vec2 resolution;
in vec2 g_uv;
in vec3 g_normal;
in float g_layer;
out vec4 fragColor;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void main(void) {
    // the skin is cut into tiny cells; in each, one hair, of a random length
    vec2 cell = floor(g_uv * vec2(400.0, 200.0));
    float len = 0.4 + 0.6 * hash(cell);
    vec2 f = fract(g_uv * vec2(400.0, 200.0)) - 0.5 - 0.3 * (vec2(hash(cell + 7.0), hash(cell + 13.0)) - 0.5);   // not quite in the middle
    float thick = 0.45 * (1.0 - g_layer / len); // thinner toward its tip
    if (g_layer > 0.0 && (g_layer > len || length(f) > thick)) discard;
    vec3 n = normalize(g_normal);
    float light = 0.25 + 0.75 * max(dot(n, normalize(vec3(-0.4, 0.7, 0.6))), 0.0);
    vec3 col = mix(vec3(0.25, 0.12, 0.05), vec3(0.95, 0.7, 0.4), g_layer) * light * (0.3 + 0.7 * g_layer);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
