#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// bricks.png holds the wall and all its smaller copies: colors on top, heights below
uniform sampler2D bricks;
const int SIZE = 512;                        // level 0 is SIZE x SIZE texels
const int TOP = 9;                           // the last level, 1 x 1
bool upsideDown;                             // set once, in main, by findOrientation()

void findOrientation() {                     // the texel (767, 300) is magenta, unless the rows start from the bottom
    vec3 c = texelFetch(bricks, ivec2(767, 300), 0).rgb;
    upsideDown = !(c.r > 0.9 && c.g < 0.1 && c.b > 0.9);
}
// texel i of a level; part 0: color, part 1: height. The wall repeats, and i.y counts up
vec4 texel(int level, ivec2 i, int part) {
    int s = SIZE >> level;
    i &= s - 1;                              // wrap around: s is a power of 2
    ivec2 at = (level == 0 ? ivec2(0) : ivec2(SIZE, SIZE - ((2 * SIZE) >> level)))
             + ivec2(i.x, s - 1 - i.y) + ivec2(0, part * SIZE);
    if (upsideDown) at.y = 2 * SIZE - 1 - at.y;
    return texelFetch(bricks, at, 0);
}
vec3 color(int level, ivec2 i) { return pow(texel(level, i, 0).rgb, vec3(2.2)); }   // in linear light
float height(int level, ivec2 i) { return texel(level, i, 1).r; }

// bilinear: the four nearest texel centers, mixed by distance
vec3 colorBilinear(int level, vec2 uv) {
    vec2 x = uv * float(SIZE >> level) - 0.5;
    ivec2 i = ivec2(floor(x));
    vec2 f = x - floor(x);
    return mix(mix(color(level, i), color(level, i + ivec2(1, 0)), f.x),
               mix(color(level, i + ivec2(0, 1)), color(level, i + ivec2(1, 1)), f.x), f.y);
}
float heightBilinear(int level, vec2 uv) {
    vec2 x = uv * float(SIZE >> level) - 0.5;
    ivec2 i = ivec2(floor(x));
    vec2 f = x - floor(x);
    return mix(mix(height(level, i), height(level, i + ivec2(1, 0)), f.x),
               mix(height(level, i + ivec2(0, 1)), height(level, i + ivec2(1, 1)), f.x), f.y);
}
// trilinear: the two levels around lod, mixed
vec3 colorTrilinear(vec2 uv, float lod) {
    lod = clamp(lod, 0.0, float(TOP));
    int l = min(int(lod), TOP - 1);
    return mix(colorBilinear(l, uv), colorBilinear(l + 1, uv), lod - float(l));
}
float heightTrilinear(vec2 uv, float lod) {
    lod = clamp(lod, 0.0, float(TOP));
    int l = min(int(lod), TOP - 1);
    return mix(heightBilinear(l, uv), heightBilinear(l + 1, uv), lod - float(l));
}
// how many texels of level 0 one pixel step covers, as a power of 2: the level to read
float levelOf(vec2 uv) {
    vec2 dx = dFdx(uv) * float(SIZE), dy = dFdy(uv) * float(SIZE);
    return log2(max(max(length(dx), length(dy)), 1e-8));
}
const float PITCH = 0.18;
const int MOST = 16;                         // samples at most along the long side

void main(void) {
    findOrientation();
    // a camera 1.6 m above an endless floor, looking toward the horizon
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 dir = normalize(vec3(p.x, p.y - PITCH, 1.6));
    float t = 1.6 / max(-dir.y, 1e-4);                          // where the ray meets the floor
    vec2 uv = (vec2(0.0, 0.4 * time) + t * dir.xz) / 2.0;      // the texture covers 2 m
    float lod = levelOf(uv);                                    // outside every if: derivatives need neighbors
    // the pixel's footprint on the texture: two vectors, in texels of level 0
    vec2 du = dFdx(uv) * float(SIZE), dv = dFdy(uv) * float(SIZE);
    float a = length(du), b = length(dv);
    vec2 major = a > b ? du : dv;
    float big = max(a, b), small = max(min(a, b), 1e-8);
    vec3 col;
    if (gl_FragCoord.x < 0.5 * resolution.x) {
        col = colorTrilinear(uv, lod);                         // one sample, sized for the long side
    } else {
        int n = int(min(ceil(big / small), float(MOST)));      // several, sized for the short side
        float l = log2(max(big / float(n), 1e-8));
        col = vec3(0.0);
        for (int k = 0; k < n; k++) {
            float s = (float(k) + 0.5) / float(n) - 0.5;      // spread along the long side
            col += colorTrilinear(uv + s * major / float(SIZE), l);
        }
        col /= float(n);
    }
    col = mix(col, pow(vec3(0.05, 0.06, 0.1), vec3(2.2)), smoothstep(-0.02, 0.0, dir.y));
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.5) col = vec3(1.0);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
