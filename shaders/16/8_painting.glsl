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

// The painting: Kuwahara's filter. Around each pixel, four squares of (r+1) x (r+1) photo pixels meet
// at the pixel. Paint the pixel with the average color of the calmest square: the one whose brightness
// varies least. Edges stay sharp, because one of the squares lies on one side of them; texture inside
// a region melts into flat strokes. r grows from 0 to 8 and back: photo, painting, photo.
float lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

void main(void) {
    float s = resolution.y / 512.0;
    int r = int(round(8.0 * (0.5 - 0.5 * cos(0.4 * time))));
    vec2 p = gl_FragCoord.xy;
    vec3 best = photoAt(p); float calm = 1e9;
    for (int q = 0; q < 4; q++) {
        ivec2 dir = ivec2(q % 2 == 0 ? -1 : 1, q < 2 ? -1 : 1);   // the square's corner, away from p
        vec3 sum = vec3(0.0); float sumL = 0.0, sumL2 = 0.0;
        for (int j = 0; j <= r; j++)
            for (int i = 0; i <= r; i++) {
                vec3 c = photoAt(p + s * vec2(dir * ivec2(i, j)));
                float L = lum(c);
                sum += c; sumL += L; sumL2 += L * L;
            }
        float n = float((r + 1) * (r + 1));
        float variance = sumL2 / n - (sumL / n) * (sumL / n);       // the mean of the squares minus the square of the mean
        if (variance < calm) { calm = variance; best = sum / n; }
    }
    float weave = 1.0 + 0.04 * float(r) / 8.0 * sin(2.4 * p.x / s) * sin(2.4 * p.y / s);   // the canvas, fading in
    fragColor = vec4(show(best * weave), 1.0);
}
