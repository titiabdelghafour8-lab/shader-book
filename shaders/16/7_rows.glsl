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

// Fourier, first pass. The crop: 128 x 128 grey values, every other photo pixel of the square around the
// mountain. For each row y and each frequency u, the sum over x of f(x, y) e^(-2 pi i u x / N).
// Only the 128 x 128 pixels in the corner of this pass are used: red is the real part, green the imaginary.
const int N = 128;
float crop(int x, int y) {                     // lake.jpg is 768 x 512; its top row is texel row 0
    ivec2 t = ivec2(256 + 2 * x, 406 - 2 * y);
    return dot(pow(texelFetch(photo, t, 0).rgb, vec3(2.2)), vec3(0.2126, 0.7152, 0.0722));
}
void main(void) {
    ivec2 uy = ivec2(gl_FragCoord.xy);
    if (uy.x >= N || uy.y >= N) { fragColor = vec4(0.0); return; }
    vec2 sum = vec2(0.0);
    for (int x = 0; x < N; x++) {
        float a = -6.2831853 * float(uy.x * x % N) / float(N);
        sum += crop(x, uy.y) * vec2(cos(a), sin(a));
    }
    fragColor = vec4(sum, 0.0, 1.0);
}
