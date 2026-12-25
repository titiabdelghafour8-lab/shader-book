#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// the CIE 1931 matching functions, as fitted by Wyman, Sloan and Shirley (2013)
float lobe(float x, float a, float b, float c, float d) {
    float t = (x - b) * (x < b ? c : d);
    return a * exp(-0.5 * t * t);
}
vec3 cmf(float l) {                          // l in nanometers
    return vec3(lobe(l, 0.362, 442.0, 0.0624, 0.0374)
              + lobe(l, 1.056, 599.8, 0.0264, 0.0323)
              + lobe(l, -0.065, 501.1, 0.0490, 0.0382),
                lobe(l, 0.821, 568.8, 0.0213, 0.0247)
              + lobe(l, 0.286, 530.9, 0.0613, 0.0322),
                lobe(l, 1.217, 437.0, 0.0845, 0.0278)
              + lobe(l, 0.681, 459.0, 0.0385, 0.0725));
}
// XYZ to the light of the three lamps of an sRGB screen (GLSL fills a matrix column by column)
const mat3 XYZ_TO_RGB = mat3( 3.2410, -0.9692,  0.0556,
                             -1.5374,  1.8760, -0.2040,
                             -0.4986,  0.0416,  1.0570);
vec3 encode(vec3 c) {                        // light to the numbers the screen wants
    c = clamp(c, 0.0, 1.0);
    return mix(12.92 * c, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    float px = 1.0 / resolution.y;
    float l = 380.0 + 400.0 * uv.x;          // 380 nm on the left, 780 nm on the right
    vec3 xyz = cmf(l);
    vec3 col;
    if (uv.y > 0.55) {                       // top: the color of each pure wavelength
        vec3 rgb = XYZ_TO_RGB * xyz;
        rgb = max(rgb, 0.0);                 // the screen can't show the negative part: drop it
        col = rgb / max(rgb.r, max(rgb.g, rgb.b));        // as bright as the screen allows
        col *= smoothstep(0.0, 0.05, xyz.y);              // and fade where the eye sees nothing
    } else {                                 // bottom: the three curves
        vec3 slope = 0.27 * (cmf(l + 0.4) - xyz) / 0.4 * 400.0 / resolution.x * resolution.y;
        vec3 d = abs(uv.y - 0.04 - 0.27 * xyz) / sqrt(1.0 + slope * slope);
        col = vec3(0.06) + vec3(1.0, 0.35, 0.3) * (1.0 - smoothstep(px, 3.0 * px, d.x))
                         + vec3(0.3, 1.0, 0.4) * (1.0 - smoothstep(px, 3.0 * px, d.y))
                         + vec3(0.35, 0.5, 1.0) * (1.0 - smoothstep(px, 3.0 * px, d.z));
        col = clamp(col, 0.0, 1.0);
        col = pow(col, vec3(2.2));           // these were chosen as screen numbers
    }
    fragColor = vec4(encode(col), 1.0);
}
