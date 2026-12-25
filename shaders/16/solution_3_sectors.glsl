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

// Solution 3: eight soft sectors instead of four squares. Each sector k is a slice of a disk of radius 6,
// weighted by a bell curve in the distance and by cos^2 of the angle from its middle direction. The
// result blends the sectors' means, each weighted by 1 / (1 + (variance / scale)^4): the calm sectors
// count, the busy ones fade, and there are no square blocks.
float lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

void main(void) {
    float s = resolution.y / 512.0;
    const int R = 6;
    vec3 m[8]; float wsum[8], l1[8], l2[8];
    for (int k = 0; k < 8; k++) { m[k] = vec3(0.0); wsum[k] = 0.0; l1[k] = 0.0; l2[k] = 0.0; }
    for (int j = -R; j <= R; j++)
        for (int i = -R; i <= R; i++) {
            float d2 = float(i * i + j * j);
            if (d2 > float(R * R)) continue;
            vec3 c = photoAt(gl_FragCoord.xy + s * vec2(i, j));
            float L = lum(c), g = exp(-d2 / (2.0 * 9.0)), ang = atan(float(j), float(i));
            for (int k = 0; k < 8; k++) {
                float cs = cos(ang - 0.7853982 * float(k));
                float w = g * (d2 == 0.0 ? 0.125 : (cs > 0.0 ? cs * cs : 0.0));
                m[k] += w * c; wsum[k] += w; l1[k] += w * L; l2[k] += w * L * L;
            }
        }
    vec3 col = vec3(0.0); float total = 0.0;
    for (int k = 0; k < 8; k++) {
        float mean = l1[k] / wsum[k], v = max(l2[k] / wsum[k] - mean * mean, 0.0);
        float a = 1.0 / (1.0 + pow(v / 1e-4, 4.0));
        col += a * m[k] / wsum[k]; total += a;
    }
    fragColor = vec4(show(col / total), 1.0);
}
