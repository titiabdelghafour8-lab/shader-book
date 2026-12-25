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

// Box blur: the average of the (2r+1) x (2r+1) photo pixels around each pixel. r grows from 0 to 8 and back.
void main(void) {
    float s = resolution.y / 512.0;              // pixels of this picture per photo pixel
    int r = int(4.5 - 4.5 * cos(0.6 * time));
    vec3 sum = vec3(0.0);
    for (int j = -r; j <= r; j++)
        for (int i = -r; i <= r; i++)
            sum += photoAt(gl_FragCoord.xy + s * vec2(i, j));
    fragColor = vec4(show(sum / float((2 * r + 1) * (2 * r + 1))), 1.0);
}
