#version 410
uniform float time;
uniform vec2 resolution;
in vec3 te_normal;
in vec3 te_pos;
out vec4 fragColor;

void main(void) {
    // left: each small triangle flat, its normal from the derivatives of position. Right: the patch's own normal
    vec3 facet = normalize(cross(dFdx(te_pos), dFdy(te_pos)));
    vec3 n = te_pos.x < 0.0 ? facet : normalize(te_normal);
    vec3 eye = normalize(vec3(2.5 * sin(0.3 * time), 2.8, 7.8) - te_pos);
    vec3 l = normalize(vec3(0.5, 0.8, 0.6));
    vec3 h = normalize(l + eye);
    vec3 col = vec3(0.85, 0.82, 0.75) * (0.08 + 0.85 * max(dot(n, l), 0.0)) + 0.5 * pow(max(dot(n, h), 0.0), 80.0);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
