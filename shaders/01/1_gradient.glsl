#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;   // from (0,0) to (1,1)
    fragColor = vec4(uv.x, uv.y, 0.0, 1.0);   // red, green, blue, opacity
}
