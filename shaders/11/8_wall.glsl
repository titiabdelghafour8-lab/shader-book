#version 150
uniform float time;
uniform vec2 resolution;
in vec3 v_pos;
in vec2 v_uv;
in vec3 v_t;
in vec3 v_b;
in vec3 v_n;
flat in int v_part;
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
const float DEPTH = 0.05;
const int LAYERS = 32;

vec3 bumpNormal(vec2 uv, float lod) {
    float e = exp2(max(lod, 0.0)) / float(SIZE);
    float hx = heightTrilinear(uv + vec2(e, 0.0), lod) - heightTrilinear(uv - vec2(e, 0.0), lod);
    float hy = heightTrilinear(uv + vec2(0.0, e), lod) - heightTrilinear(uv - vec2(0.0, e), lod);
    return normalize(vec3(-DEPTH * hx / (2.0 * e), -DEPTH * hy / (2.0 * e), 1.0));
}
vec2 parallax(vec2 uv, vec3 v, float lod) {
    vec2 step = -v.xy / max(v.z, 0.05) * DEPTH / float(LAYERS);
    float d = 0.0, layer = 1.0 / float(LAYERS);
    float h = heightTrilinear(uv, lod), prevGap = 1.0 - h;
    for (int k = 0; k < LAYERS; k++) {
        float gap = (1.0 - h) - d;
        if (gap <= 0.0) return uv - gap / (gap - prevGap) * step;
        prevGap = gap; uv += step; d += layer;
        h = heightTrilinear(uv, lod);
    }
    return uv;
}

void main(void) {
    findOrientation();
    float lod = levelOf(v_uv);               // first, while every pixel runs the same code
    vec3 eye = vec3(-1.4 + 0.3 * sin(0.2 * time), 1.5, 2.0);
    vec3 lamp = vec3(0.3 + 1.8 * sin(0.45 * time), 1.3 + 0.4 * sin(0.8 * time), 0.9 + 0.2 * sin(0.9 * time));
    mat3 frame = mat3(normalize(v_t), normalize(v_b), normalize(v_n));   // columns: the wall's axes in the world
    vec3 toEye = normalize(eye - v_pos);
    vec3 col;
    if (v_part == 0) {
        vec3 v = toEye * frame;              // the same vector in the wall's frame: dot with each axis
        vec2 uv = parallax(v_uv, v, lod);
        vec3 n = frame * bumpNormal(uv, lod);                    // back to the world
        vec3 l = lamp - v_pos;
        float lit = max(dot(n, normalize(l)), 0.0) * 2.2 / dot(l, l);
        float moon = 0.04 * max(dot(n, normalize(vec3(0.3, 1.0, 0.6))), 0.0);
        col = colorTrilinear(uv, lod) * (0.01 + moon + lit * vec3(1.0, 0.75, 0.45));
    } else {
        vec3 l = lamp - v_pos;
        float lit = max(normalize(l).y, 0.0) * 2.2 / dot(l, l);
        col = vec3(0.09, 0.08, 0.07) * (0.03 + lit * vec3(1.0, 0.75, 0.45));
    }
    col = mix(col, pow(vec3(0.05, 0.06, 0.1), vec3(2.2)), 1.0 - exp(-0.02 * dot(v_pos - eye, v_pos - eye)));
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
