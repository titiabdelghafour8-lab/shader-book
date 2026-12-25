#version 150
uniform float time;
uniform vec2 resolution;
in vec3 v_pos;
in vec3 v_normal;
in vec2 v_uv;
flat in int v_pane;
out vec4 fragColor;

const int PANES = 6;
// pane k stands on a circle that turns; it faces the circle's center
vec3 paneCenter(int k) {
    float a = 6.2832 * float(k) / float(PANES) + 0.3 * time;
    return vec3(1.4 * cos(a), 0.55, 1.4 * sin(a));
}
vec3 paneColor(int k) { return 0.5 + 0.5 * cos(6.2832 * (float(k) / float(PANES) + vec3(0.0, 0.33, 0.67))); }
const vec3 EYE = vec3(0.0, 2.2, 5.0);

void main(void) {
    vec3 l = normalize(vec3(-0.4, 0.8, 0.4));
    if (v_pane < 0) {                        // the floor: opaque, alpha 1
        vec2 g = floor(2.0 * v_pos.xz);
        vec3 col = mix(vec3(0.75), vec3(0.35), mod(g.x + g.y, 2.0)) * (0.3 + 0.7 * l.y);
        col *= exp(-0.08 * dot(v_pos.xz, v_pos.xz));
        fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
        return;
    }
    // glass: lets through (1 - a) of what is behind, and adds its own tint and a reflection, premultiplied
    vec3 n = normalize(v_normal), v = normalize(EYE - v_pos);
    if (dot(n, v) < 0.0) n = -n;
    float fresnel = 0.04 + 0.96 * pow(1.0 - dot(n, v), 5.0);  // more reflection at a low angle (chapter 24)
    float a = 0.6 + 0.35 * fresnel;
    vec3 tint = paneColor(v_pane) * 0.85;
    vec2 e = min(v_uv, 1.0 - v_uv);
    float frame = 1.0 - smoothstep(0.015, 0.03, min(e.x, e.y));   // a thin frame
    vec3 col = mix(tint, vec3(0.9), fresnel) + 0.6 * pow(max(dot(reflect(-l, n), v), 0.0), 40.0);
    a = mix(a, 1.0, frame); col = mix(col, vec3(0.08), frame);
    // the screen gets pow(1/2.2) only at the end: here we blend in screen numbers, an approximation
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)) * a, a);
}
