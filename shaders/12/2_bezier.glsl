#version 410
uniform float time;
uniform vec2 resolution;
in vec3 te_pos;
in vec3 te_normal;
in vec2 te_uv;
flat in int te_kind;
out vec4 fragColor;

void main(void) {
    vec3 n = normalize(te_normal);
    if (!gl_FrontFacing) n = -n;             // we see the surface from both sides
    vec3 l = normalize(vec3(0.4, 0.9, 0.3));
    vec3 base;
    if (te_kind == 0) {                      // the patch: half its squares cut out, to see the net through it
        vec2 g = abs(fract(8.0 * te_uv + 0.5) - 0.5) / fwidth(8.0 * te_uv);
        float line = 1.0 - smoothstep(0.5, 1.5, min(g.x, g.y));
        vec2 cell = floor(8.0 * te_uv);
        if (mod(cell.x + cell.y, 2.0) > 0.5 && line < 0.5) discard;
        base = mix(vec3(0.95, 0.6, 0.25), vec3(0.25, 0.15, 0.08), line);
    } else base = te_kind == 1 ? vec3(0.9, 0.2, 0.2) : vec3(0.75);
    vec3 col = base * (0.15 + 0.85 * max(dot(n, l), 0.0));
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
