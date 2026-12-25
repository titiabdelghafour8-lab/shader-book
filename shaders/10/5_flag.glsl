#version 150
uniform float time;
uniform vec2 resolution;
in vec3 v_normal;
in vec2 v_uv;
flat in int v_part;
out vec4 fragColor;

void main(void) {
    vec3 n = normalize(v_normal);
    if (!gl_FrontFacing) n = -n;             // the flag has two sides; the back one sees -n
    vec3 l = normalize(vec3(0.4, 0.7, 0.6));
    float sun = max(dot(n, l), 0.0);
    vec3 base = vec3(0.7);
    if (v_part == 0) {                       // a flag of three bands
        base = v_uv.y > 0.66 ? vec3(0.95, 0.55, 0.1) : v_uv.y > 0.33 ? vec3(0.95, 0.9, 0.8) : vec3(0.1, 0.55, 0.5);
    }
    vec3 col = base * (0.12 + 0.88 * sun);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
