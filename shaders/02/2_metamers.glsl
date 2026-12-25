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

const float N = 200.0;                       // steps of 2 nm, from 380 to 780
float bump(float l, float c) { return exp(-0.5 * pow((l - c) / 8.0, 2.0)); }
vec3 peaks = vec3(450.0, 540.0, 610.0);      // light B: three narrow lamps
vec3 weights;                                // ... at strengths we solve for in main

float lightA(float l) { return 1.0; }        // light A: the same power everywhere
float lightB(float l) {
    return dot(weights, vec3(bump(l, peaks.x), bump(l, peaks.y), bump(l, peaks.z)));
}
float cloth(int k, float l) {                // how much of each wavelength a cloth sends back
    if (k == 0) return 0.9;                                      // white
    if (k == 1) return 0.05 + 0.9 * exp(-0.5 * pow((l - 580.0) / 18.0, 2.0));   // yellow
    if (k == 2) return 0.05 + 0.9 / (1.0 + exp((600.0 - l) / 12.0));            // red
    return 0.05 + 0.9 * exp(-0.5 * pow((l - 495.0) / 18.0, 2.0));               // cyan
}
vec3 seen(bool b, int k) {                   // the XYZ of cloth k under light A or B
    vec3 xyz = vec3(0.0);
    for (float i = 0.0; i < N; i += 1.0) {
        float l = 381.0 + 2.0 * i;
        xyz += (b ? lightB(l) : lightA(l)) * cloth(k, l) * cmf(l) * 2.0;
    }
    return xyz;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    // three equations, three unknowns: light B must have the XYZ of light A
    vec3 target = vec3(0.0);
    mat3 K = mat3(0.0);
    for (float i = 0.0; i < N; i += 1.0) {
        float l = 381.0 + 2.0 * i;
        target += cmf(l) * 2.0;
        K[0] += bump(l, peaks.x) * cmf(l) * 2.0;
        K[1] += bump(l, peaks.y) * cmf(l) * 2.0;
        K[2] += bump(l, peaks.z) * cmf(l) * 2.0;
    }
    weights = inverse(K) * target;
    vec3 white = XYZ_TO_RGB * target;        // light A, seen directly: we call it white

    bool b = p.x > 0.0;                      // left half: light A, right half: light B
    float x = p.x + (b ? 0.0 : 1.78);        // 0 to 1.78 across each half
    vec3 col = vec3(0.012);
    // top: the spectrum of the light, filled with the colors of the first picture
    if (p.y > 0.25 && x > 0.14 && x < 1.64) {
        float l = 380.0 + 400.0 * (x - 0.14) / 1.5;
        float s = (b ? lightB(l) : lightA(l)) / 4.2;
        vec3 rgb = XYZ_TO_RGB * cmf(l);
        rgb = max(rgb, 0.0);
        rgb /= max(rgb.r, max(rgb.g, rgb.b));
        float h = (p.y - 0.3) / 0.6;
        if (h > 0.0 && h < s) col = 0.6 * rgb * smoothstep(0.0, 0.05, cmf(l).y);
        col += 0.5 * (1.0 - smoothstep(px, 2.0 * px, abs(h - s) * 0.6));
    }
    // bottom: four cloths under that light
    float k = floor((x - 0.13) / 0.38);
    vec2 c = vec2(0.13 + 0.38 * k + 0.17, -0.35);
    if (k >= 0.0 && k < 4.0 && abs(x - c.x) < 0.16 && abs(p.y - c.y) < 0.4) {
        col = XYZ_TO_RGB * seen(b, int(k)) / white;
    }
    col = mix(col, vec3(0.5), 1.0 - smoothstep(px, 2.0 * px, abs(p.x)));   // the line between
    fragColor = vec4(encode(col), 1.0);
}
