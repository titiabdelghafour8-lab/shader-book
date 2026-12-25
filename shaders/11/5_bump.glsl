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
const float DEPTH = 0.05;                    // the deepest mortar, for a wall 1 unit wide per repeat

// the normal of the bumpy wall, in the wall's own frame: x along u, y along v, z out of the wall
vec3 bumpNormal(vec2 uv, float lod) {
    float e = exp2(max(lod, 0.0)) / float(SIZE);              // one texel of the level we read
    float hx = heightTrilinear(uv + vec2(e, 0.0), lod) - heightTrilinear(uv - vec2(e, 0.0), lod);
    float hy = heightTrilinear(uv + vec2(0.0, e), lod) - heightTrilinear(uv - vec2(0.0, e), lod);
    // the surface is (u, v, DEPTH h): its slopes are DEPTH dh/du and DEPTH dh/dv
    return normalize(vec3(-DEPTH * hx / (2.0 * e), -DEPTH * hy / (2.0 * e), 1.0));
}

void main(void) {
    findOrientation();
    vec2 uv = (gl_FragCoord.xy - 0.5 * resolution) / resolution.y * 1.2 + vec2(0.1, 0.3);
    float lod = levelOf(uv);
    vec3 pos = vec3(uv, 0.0);                                   // the wall is the plane z = 0
    vec3 lamp = vec3(vec2(0.1, 0.3) + 0.45 * vec2(cos(0.7 * time), sin(0.5 * time)), 0.25);
    vec3 n = gl_FragCoord.x < 0.5 * resolution.x ? vec3(0.0, 0.0, 1.0) : bumpNormal(uv, lod);
    vec3 l = lamp - pos;
    float light = max(dot(n, normalize(l)), 0.0) * 0.08 / dot(l, l);
    vec3 col = colorTrilinear(uv, lod) * (0.03 + light);
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.5) col = vec3(1.0);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
