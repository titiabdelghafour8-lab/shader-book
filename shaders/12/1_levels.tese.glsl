#version 410
uniform float time;
uniform vec2 resolution;
layout(quads, fractional_odd_spacing, cw) in;
in vec3 tc_corner[];
out vec3 te_pos;
out vec3 te_normal;

void main(void) {
    vec2 uv = gl_TessCoord.xy;               // where this new corner is, in the square [0, 1]^2
    vec3 p = mix(mix(tc_corner[0], tc_corner[1], uv.x), mix(tc_corner[3], tc_corner[2], uv.x), uv.y);
    te_pos = p;
    te_normal = vec3(0.0, 0.0, 1.0);
    gl_Position = vec4(p.xy * vec2(0.9 * resolution.y / resolution.x, 0.9), 0.0, 1.0);
}
