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

// Gaussian blur, first pass: across. Each pixel averages the photo pixels on its row, weighted by the bell
// curve exp(-x^2 / (2 sigma^2)), out to 3 sigma. The next pass does the same down the columns.
float sigmaAt(float t) { return 4.5 - 3.5 * cos(0.5 * t); }   // 1 to 8 photo pixels

void main(void) {
    float s = resolution.y / 512.0, sigma = sigmaAt(time);
    int r = int(ceil(3.0 * sigma));
    vec3 sum = vec3(0.0); float total = 0.0;
    for (int i = -r; i <= r; i++) {
        float w = exp(-float(i * i) / (2.0 * sigma * sigma));
        sum += w * photoAt(gl_FragCoord.xy + vec2(s * float(i), 0.0));
        total += w;
    }
    fragColor = vec4(sum / total, 1.0);          // linear light, kept in a float picture
}
