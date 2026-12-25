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

// Edges with Sobel's kernels. The brightness changes fastest across an edge: its gradient is long there.
// Color shows the gradient's direction, brightness its length. Over time, the photo fades in under it.
float lum(vec2 px) { return dot(photoAt(px), vec3(0.2126, 0.7152, 0.0722)); }

void main(void) {
    float s = resolution.y / 512.0;
    vec2 p = gl_FragCoord.xy;
    float a = lum(p + s * vec2(-1, 1)), b = lum(p + s * vec2(0, 1)), c = lum(p + s * vec2(1, 1));
    float d = lum(p + s * vec2(-1, 0)),                              f = lum(p + s * vec2(1, 0));
    float g = lum(p + s * vec2(-1, -1)), h = lum(p + s * vec2(0, -1)), i = lum(p + s * vec2(1, -1));
    float gx = ((c + 2.0 * f + i) - (a + 2.0 * d + g)) / 8.0;    // d/dx, smoothed along y
    float gy = ((a + 2.0 * b + c) - (g + 2.0 * h + i)) / 8.0;    // d/dy, smoothed along x
    float len = length(vec2(gx, gy)), ang = atan(gy, gx);
    vec3 hue = 0.5 + 0.5 * cos(ang + vec3(0.0, 2.094, 4.189));
    vec3 col = hue * clamp(6.0 * len, 0.0, 1.0);
    col += 0.25 * (0.5 - 0.5 * cos(0.4 * time)) * photoAt(p);
    fragColor = vec4(show(col), 1.0);
}
