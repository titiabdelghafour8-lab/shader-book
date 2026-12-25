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

// Solution 1: sharpening. Blur, then push each pixel away from its blur: photo + k (photo - blur).
// Right of the line, k = 1.5; left of it, the photo.
void main(void) {
    float s = resolution.y / 512.0, sigma = 1.5;
    vec3 blur = vec3(0.0); float total = 0.0;
    for (int j = -4; j <= 4; j++)
        for (int i = -4; i <= 4; i++) {
            float w = exp(-float(i * i + j * j) / (2.0 * sigma * sigma));
            blur += w * photoAt(gl_FragCoord.xy + s * vec2(i, j));
            total += w;
        }
    blur /= total;
    vec3 c = photoAt(gl_FragCoord.xy);
    float line = resolution.x * (0.5 + 0.3 * sin(0.37 * time));
    vec3 col = gl_FragCoord.x < line ? c : max(c + 1.5 * (c - blur), 0.0);
    col = mix(col, vec3(1.0), step(abs(gl_FragCoord.x - line), 1.0));
    fragColor = vec4(show(col), 1.0);
}
