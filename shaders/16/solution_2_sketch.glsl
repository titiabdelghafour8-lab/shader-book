#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D photo;        // the picture textures/lake.jpg
out vec4 fragColor;

// The photo at a pixel of this picture, in linear light (chapter 2). Its image's top row is texel row 0.
vec3 photoAt(vec2 px) {
    ivec2 size = textureSize(photo, 0);
    vec2 uv = px / resolution;
    ivec2 t = clamp(ivec2(uv.x * float(size.x), (1.0 - uv.y) * float(size.y)), ivec2(0), size - 1);
    return pow(texelFetch(photo, t, 0).rgb, vec3(2.2));
}
vec3 show(vec3 c) { return pow(clamp(c, 0.0, 1.0), vec3(1.0 / 2.2)); }

// Solution 2: a pencil sketch. Blur the brightness twice, with sigma 1 and 1.6, and subtract: the
// difference of Gaussians is near 0 where the photo is smooth, and swings at edges. Draw dark where it
// dips below a small negative threshold: the dark side of each edge.
float lum(vec2 px) { return dot(photoAt(px), vec3(0.2126, 0.7152, 0.0722)); }

void main(void) {
    float s = resolution.y / 512.0, s1 = 1.0, s2 = 1.6;
    float a = 0.0, b = 0.0, ta = 0.0, tb = 0.0;
    for (int j = -5; j <= 5; j++)
        for (int i = -5; i <= 5; i++) {
            float d2 = float(i * i + j * j), L = pow(lum(gl_FragCoord.xy + s * vec2(i, j)), 1.0 / 2.2);
            float wa = exp(-d2 / (2.0 * s1 * s1)), wb = exp(-d2 / (2.0 * s2 * s2));
            a += wa * L; ta += wa; b += wb * L; tb += wb;
        }
    float dog = a / ta - b / tb;
    float ink = smoothstep(-0.004, -0.02, dog);
    vec3 paper = vec3(0.96, 0.94, 0.89) * (0.97 + 0.03 * sin(gl_FragCoord.y * 1.3 / s + 2.0 * sin(gl_FragCoord.x * 0.07 / s)));
    fragColor = vec4(mix(paper, vec3(0.18, 0.17, 0.2), ink), 1.0);
}
