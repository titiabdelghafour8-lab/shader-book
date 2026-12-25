#version 150
uniform float time;
uniform vec2 resolution;
in vec3 v_normal;
in vec2 v_uv;
out vec4 fragColor;

void main(void) {
    vec3 n = normalize(v_normal);
    float sun = max(dot(n, normalize(vec3(0.5, 0.7, 0.6))), 0.0);
    float stripe = step(0.5, fract(8.0 * v_uv.y));          // stripes along the tube show the twist
    vec3 base = mix(vec3(0.95, 0.6, 0.25), vec3(0.3, 0.5, 0.9), stripe);
    vec3 col = base * (0.1 + 0.9 * sun);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
