#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

vec3 encode(vec3 c) {
    c = clamp(c, 0.0, 1.0);
    return mix(12.92 * c, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}
vec3 decode(vec3 c) {                        // the screen's side: numbers to light
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}
const float LEVELS = 255.0;                  // 8 bits: 0 to 255
const float TOP = 0.1;                       // the ramp goes from no light to a tenth of white

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    vec3 light = vec3(TOP * uv.x);           // the light we want, growing to the right
    vec3 shown;
    if (uv.y > 0.5) {                        // top: store the light itself in 8 bits
        vec3 stored = floor(light * LEVELS + 0.5) / LEVELS;
        shown = stored;
    } else {                                 // bottom: store the screen's numbers in 8 bits
        vec3 stored = floor(encode(light) * LEVELS + 0.5) / LEVELS;
        shown = decode(stored);
    }
    if (abs(uv.y - 0.5) < 1.0 / resolution.y) shown = vec3(0.3);
    fragColor = vec4(encode(shown), 1.0);
}
