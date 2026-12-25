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

// Bloom, first pass: keep only what is brighter than a threshold, in linear light.
void main(void) {
    vec3 c = photoAt(gl_FragCoord.xy);
    float b = max(max(c.r, c.g), c.b);
    fragColor = vec4(c * max(b - 0.7, 0.0) / max(b, 1e-4) * 8.0, 1.0);
}
