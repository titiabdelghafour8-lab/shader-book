#version 150
in vec3 v_color;
out vec4 fragColor;

// Each point adds a little light; where many points land, the light piles up.
void main(void) {
    fragColor = vec4(v_color, 1.0);
}
