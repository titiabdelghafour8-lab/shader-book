#version 410
uniform float time;
uniform vec2 resolution;
in vec3 te_pos;
in vec3 te_normal;
in vec2 te_uv;
out vec4 fragColor;

void main(void) {
    vec3 n = normalize(te_normal);
    if (!gl_FrontFacing) n = -n;
    vec3 l = normalize(vec3(0.3, 0.9, 0.4)), h = normalize(l + normalize(vec3(0.0, 6.5, 8.0) - te_pos));
    vec2 e = min(te_uv, 1.0 - te_uv) / fwidth(te_uv);       // the patch's own border
    float border = 1.0 - smoothstep(0.5, 1.5, min(e.x, e.y));
    vec3 col = vec3(0.2, 0.45, 0.7) * (0.1 + 0.9 * max(dot(n, l), 0.0)) + 0.4 * pow(max(dot(n, h), 0.0), 60.0);
    col = mix(col, vec3(0.95, 0.85, 0.3), 0.7 * border);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
