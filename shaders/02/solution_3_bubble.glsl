#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float lobe(float x, float a, float b, float c, float d) {
    float t = (x - b) * (x < b ? c : d);
    return a * exp(-0.5 * t * t);
}
vec3 cmf(float l) {
    return vec3(lobe(l, 0.362, 442.0, 0.0624, 0.0374)
              + lobe(l, 1.056, 599.8, 0.0264, 0.0323)
              + lobe(l, -0.065, 501.1, 0.0490, 0.0382),
                lobe(l, 0.821, 568.8, 0.0213, 0.0247)
              + lobe(l, 0.286, 530.9, 0.0613, 0.0322),
                lobe(l, 1.217, 437.0, 0.0845, 0.0278)
              + lobe(l, 0.681, 459.0, 0.0385, 0.0725));
}
const mat3 XYZ_TO_RGB = mat3( 3.2410, -0.9692,  0.0556,
                             -1.5374,  1.8760, -0.2040,
                             -0.4986,  0.0416,  1.0570);
vec3 encode(vec3 c) {
    c = clamp(c, 0.0, 1.0);
    return mix(12.92 * c, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

const float N_FILM = 1.33;                   // soapy water
const float R2 = 0.0201;                     // r^2, with r = (n - 1) / (n + 1)

// two reflections, half a wave apart at d = 0: 4 r^2 sin^2(2 pi n d / l)
float film(float l, float d) {
    float s = sin(6.2831853 * N_FILM * d / l);
    return 4.0 * R2 * s * s;
}
vec3 seen(float d) {                         // white light, reflected by a film d nm thick
    vec3 xyz = vec3(0.0);
    for (float l = 381.0; l < 780.0; l += 4.0) xyz += film(l, d) * cmf(l) * 4.0;
    return xyz;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float r = length(p);
    vec3 white = XYZ_TO_RGB * vec3(106.7, 106.9, 106.8);   // the sum of each curve: our white
    vec3 col = vec3(0.02, 0.02, 0.03);
    if (r < 0.9) {
        // the soap runs down: thin at the top, thick at the bottom, stirred by slow swirls
        float h = 0.5 - 0.5 * p.y / 0.9;
        float swirl = 0.12 * sin(5.0 * p.x + 3.0 * p.y + 0.7 * time) * sin(4.0 * p.y - 2.0 * p.x - 0.5 * time);
        float d = 1100.0 * clamp(h * h + swirl * h, 0.0, 1.0);
        col += 6.0 * XYZ_TO_RGB * seen(d) / white;          // brighter, as a lit bubble
        col *= 1.0 - smoothstep(0.88, 0.9, r);
    }
    fragColor = vec4(encode(col), 1.0);
}
