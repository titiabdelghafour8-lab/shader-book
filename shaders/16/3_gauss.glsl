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
uniform sampler2D across;       // the first pass, 3_across (Previous Render Pass)

// Gaussian blur, second pass: down. Left of the moving line, the photo; right of it, the blurred photo.
float sigmaAt(float t) { return 4.5 - 3.5 * cos(0.5 * t); }

void main(void) {
    float s = resolution.y / 512.0, sigma = sigmaAt(time);
    int r = int(ceil(3.0 * sigma));
    vec3 sum = vec3(0.0); float total = 0.0;
    for (int j = -r; j <= r; j++) {
        float w = exp(-float(j * j) / (2.0 * sigma * sigma));
        ivec2 p = clamp(ivec2(gl_FragCoord.xy + vec2(0.0, s * float(j))), ivec2(0), ivec2(resolution) - 1);
        sum += w * texelFetch(across, p, 0).rgb;
        total += w;
    }
    vec3 col = sum / total;
    float line = resolution.x * (0.5 + 0.3 * sin(0.37 * time));
    if (gl_FragCoord.x < line) col = photoAt(gl_FragCoord.xy);
    col = mix(col, vec3(1.0), step(abs(gl_FragCoord.x - line), 1.0));
    fragColor = vec4(show(col), 1.0);
}
