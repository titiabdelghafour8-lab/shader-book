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
uniform sampler2D freqs;     // the second pass, 7_columns
uniform sampler2D half_back;    // the third pass, 7_back

// Fourier, last pass. Left: the crop. Middle: the size of each frequency, low ones in the center, and
// the circle of those kept. Right: the crop rebuilt from the kept frequencies only.
const int N = 128;
vec2 mul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }
float crop(int x, int y) {                     // lake.jpg is 768 x 512; its top row is texel row 0
    ivec2 t = ivec2(256 + 2 * x, 406 - 2 * y);
    return dot(pow(texelFetch(photo, t, 0).rgb, vec3(2.2)), vec3(0.2126, 0.7152, 0.0722));
}
void main(void) {
    float side = min(resolution.x / 3.2, resolution.y * 0.9);
    vec2 corner = vec2((resolution.x - 3.0 * side) / 4.0, (resolution.y - side) / 2.0);
    int panel = int(floor((gl_FragCoord.x - corner.x) / (side + corner.x)));
    vec2 q = (gl_FragCoord.xy - corner - vec2(float(panel) * (side + corner.x), 0.0)) / side;
    vec3 col = vec3(0.97, 0.96, 0.93);
    if (panel >= 0 && panel < 3 && all(greaterThanEqual(q, vec2(0.0))) && all(lessThan(q, vec2(1.0)))) {
        ivec2 xy = ivec2(q * float(N));
        if (panel == 0) col = show(vec3(crop(xy.x, xy.y)));
        if (panel == 1) {
            ivec2 uv = (xy + N / 2) % N;                       // move frequency 0 to the center
            float m = length(texelFetch(freqs, uv, 0).rg);
            col = vec3(clamp(log(1.0 + m) / log(1.0 + 0.3 * float(N * N)), 0.0, 1.0));
            float radius = pow(2.0, 1.0 + 6.0 * fract(time / 12.0));
            float d = length(q * float(N) - float(N / 2));
            col = mix(col, vec3(0.9, 0.3, 0.2), smoothstep(1.0, 0.0, abs(d - radius) * side / float(N) - 0.5));
        }
        if (panel == 2) {                                      // the row sums, undone: sum over u, divided by N
            vec2 sum = vec2(0.0);
            for (int u = 0; u < N; u++) {
                float a = 6.2831853 * float(u * xy.x % N) / float(N);
                sum += mul(texelFetch(half_back, ivec2(u, xy.y), 0).rg, vec2(cos(a), sin(a)));
            }
            col = show(vec3(sum.x / float(N)));
        }
    }
    fragColor = vec4(col, 1.0);
}
