#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

vec3 encode(vec3 c) {
    c = clamp(c, 0.0, 1.0);
    return mix(12.92 * c, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}
vec3 decode(vec3 c) {
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}
vec3 palette(float x) {                      // chapter 1, as screen numbers
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.33, 0.67)));
}

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    vec3 screen = palette(uv.x + 0.05 * time);
    vec3 col = screen;                       // top: the colors
    if (uv.y < 2.0 / 3.0)                    // middle: the mean of the three numbers
        col = vec3((screen.r + screen.g + screen.b) / 3.0);
    if (uv.y < 1.0 / 3.0)                    // bottom: the luminance Y of the light
        col = encode(vec3(dot(decode(screen), vec3(0.2126, 0.7152, 0.0722))));
    float edge = abs(fract(3.0 * uv.y + 0.5) - 0.5) / 3.0 * resolution.y;   // pixels to a border
    col *= smoothstep(0.5, 1.5, edge);
    fragColor = vec4(col, 1.0);
}
