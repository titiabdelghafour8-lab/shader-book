#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;


// A big picture of random numbers, for 2_reads to read: as large as the window, 16 bytes per pixel.
// In KodeLife: a render pass with this file and Render Target RGBA 32F.
void main(void) {
    vec2 p = gl_FragCoord.xy;
    fragColor = vec4(fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453), fract(sin(dot(p, vec2(39.346, 11.135))) * 24634.6345), 0.0, 1.0);
}
