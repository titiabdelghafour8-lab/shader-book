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
uniform sampler2D glow;         // the second pass, 5_across

// Bloom, last pass: blur the glow down, and add it to the photo. Its strength swells and fades.
void main(void) {
    float s = resolution.y / 512.0, sigma = 20.0;
    vec3 sum = vec3(0.0); float total = 0.0;
    for (int j = -60; j <= 60; j++) {
        float w = exp(-float(j * j) / (2.0 * sigma * sigma));
        ivec2 p = clamp(ivec2(gl_FragCoord.xy + vec2(0.0, s * float(j))), ivec2(0), ivec2(resolution) - 1);
        sum += w * texelFetch(glow, p, 0).rgb;
        total += w;
    }
    float strength = 0.5 - 0.5 * cos(0.7 * time);
    vec3 col = photoAt(gl_FragCoord.xy) + strength * sum / total;
    fragColor = vec4(show(col / (1.0 + 0.3 * col)), 1.0);       // a gentle tone map keeps the sum below white
}
