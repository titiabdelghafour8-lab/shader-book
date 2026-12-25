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
// Oklab (Ottosson, 2020): a linear map, a cube root, a linear map
const mat3 RGB_TO_LMS = mat3(0.4122, 0.2119, 0.0883,
                             0.5363, 0.6807, 0.2817,
                             0.0514, 0.1074, 0.6300);
const mat3 LMS_TO_LAB = mat3(0.2105, 1.9780, 0.0259,
                             0.7936, -2.4286, 0.7828,
                            -0.0041, 0.4506, -0.8087);
vec3 cbrt(vec3 x) { return sign(x) * pow(abs(x), vec3(1.0 / 3.0)); }
vec3 toLab(vec3 rgb) { return LMS_TO_LAB * cbrt(RGB_TO_LMS * rgb); }
vec3 fromLab(vec3 lab) {
    vec3 lms = inverse(LMS_TO_LAB) * lab;
    return inverse(RGB_TO_LMS) * (lms * lms * lms);
}

const vec3 A = vec3(0.10, 0.12, 0.45);       // two screen colors, as you'd pick them
const vec3 B = vec3(1.00, 0.85, 0.30);

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    float px = 1.0 / resolution.y;
    float t = clamp((uv.x - 0.05) / 0.9, 0.0, 1.0);
    float band = floor(uv.y * 3.0);           // 2: top, 1: middle, 0: bottom
    vec3 light;
    if (band == 2.0)      light = decode(mix(A, B, t));                    // mix the numbers
    else if (band == 1.0) light = mix(decode(A), decode(B), t);            // mix the light
    else                  light = fromLab(mix(toLab(decode(A)), toLab(decode(B)), t));  // mix in Oklab

    // how light it looks: Oklab's L, drawn as a curve in the band
    float L = toLab(light).x;
    float y = fract(uv.y * 3.0);
    float curve = abs(y - (0.15 + 0.7 * L)) / 3.0;
    vec3 col = mix(light, vec3(1.0), 1.0 - smoothstep(px, 2.5 * px, curve));
    col *= smoothstep(0.0, 2.0 * px, abs(fract(uv.y * 3.0 + 0.5) - 0.5) / 3.0);   // gaps between bands
    fragColor = vec4(encode(col), 1.0);
}
