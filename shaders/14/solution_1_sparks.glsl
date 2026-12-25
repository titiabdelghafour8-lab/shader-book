#version 150
uniform float time;
uniform vec2 resolution;
in vec3 v_normal;
in vec3 v_color;
flat in float v_glow;
out vec4 fragColor;

void main(void) {
    // brightest where the ball faces us, fading to its rim: a soft dot. Alpha 0: nothing is hidden
    float facing = max(normalize(v_normal).z, 0.0);
    vec3 light = v_color * pow(facing, 3.0) * v_glow * 0.8;
    fragColor = vec4(light, 0.0);
}
