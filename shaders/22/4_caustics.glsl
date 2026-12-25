#version 150
// Caustics, fragment shader. A small piece of the surface, of area A, sends its light to a piece of the
// floor of area A'. The light per area there is multiplied by A / A' = 1 / |det J|. Where the map folds,
// det J = 0, and the light is brightest: the bright lines. Pieces that overlap add up (additive blending).
uniform float time;
uniform vec2 resolution;
in vec2 before, after;
out vec4 fragColor;

void main(void) {
    float a = abs(determinant(mat2(dFdx(before), dFdy(before))));
    float b = abs(determinant(mat2(dFdx(after), dFdy(after))));
    float light = a / max(b, 1e-9);
    fragColor = vec4(vec3(0.25 * min(light, 40.0)), 1.0);   // 0.25: what one layer of flat water gives
}
