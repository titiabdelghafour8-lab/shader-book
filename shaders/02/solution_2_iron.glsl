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
vec3 filmic(vec3 x) {
    return clamp(x * (2.51 * x + 0.03) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
}

// Planck's law, without its constants: they cancel when we compare two temperatures
float planck(float l, float T) {             // l in nm, T in kelvin
    float x = 1.4388e7 / (l * T);            // hc / (l k T)
    if (x > 80.0) return 0.0;                // exp would overflow; the light is 0 anyway
    float u = l / 500.0;                     // keep l^5 small
    return 1.0 / (u * u * u * u * u * (exp(x) - 1.0));
}
vec3 glow(float T) {                         // the XYZ of a black body at T, by sum over l
    vec3 xyz = vec3(0.0);
    for (float l = 381.0; l < 780.0; l += 4.0) xyz += planck(l, T) * cmf(l) * 4.0;
    return xyz;
}

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 col;
    if (uv.y < 0.25) {                       // the strip: 1000 K to 12000 K, color only
        float T = mix(1000.0, 12000.0, uv.x);
        vec3 rgb = max(XYZ_TO_RGB * glow(T), 0.0);
        col = rgb / max(rgb.r, max(rgb.g, rgb.b));
    } else {                                 // a bar, hot in the middle, cooling with time
        float cool = 1.0 + 0.5 * sin(0.4 * time);
        float T = mix(800.0, 2600.0 / cool, exp(-p.x * p.x));
        float bar = 1.0 - smoothstep(0.25, 0.26, abs(p.y - 0.25));
        vec3 light = XYZ_TO_RGB * glow(T) / glow(1500.0).y;   // 1500 K is our unit of light
        col = filmic(max(light, 0.0) * bar) + vec3(0.01);
    }
    fragColor = vec4(encode(col), 1.0);
}
