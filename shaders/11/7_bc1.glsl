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

// the stored screen numbers of texel i, in [0, 1]
vec3 stored(ivec2 i) { return texel(0, i, 0).rgb; }

// round to the 5, 6 and 5 bits of a 16-bit color
vec3 to565(vec3 c) { return vec3(round(c.r * 31.0) / 31.0, round(c.g * 63.0) / 63.0, round(c.b * 31.0) / 31.0); }

// texel i after a trip through BC1: its 4 x 4 block keeps two colors, and 2 bits per texel to choose among four
vec3 bc1(ivec2 i) {
    ivec2 corner = i & ~3;                   // the block's first texel
    vec3 lo = vec3(1.0), hi = vec3(0.0), mean = vec3(0.0);
    for (int k = 0; k < 16; k++) {
        vec3 c = stored(corner + ivec2(k & 3, k >> 2));
        lo = min(lo, c); hi = max(hi, c); mean += c / 16.0;
    }
    // does green (and blue) go up or down when red goes up? Then use that diagonal of the box
    float rg = 0.0, rb = 0.0;
    for (int k = 0; k < 16; k++) {
        vec3 d = stored(corner + ivec2(k & 3, k >> 2)) - mean;
        rg += d.r * d.g; rb += d.r * d.b;
    }
    if (rg < 0.0) { float t = lo.g; lo.g = hi.g; hi.g = t; }
    if (rb < 0.0) { float t = lo.b; lo.b = hi.b; hi.b = t; }
    vec3 inset = (hi - lo) / 16.0;           // pull the ends in a little: extremes are rare
    vec3 c0 = to565(hi - inset), c1 = to565(lo + inset);
    vec3 pal[4] = vec3[4](c0, c1, (2.0 * c0 + c1) / 3.0, (c0 + 2.0 * c1) / 3.0);
    vec3 c = stored(i), best = c0;
    float bestD = 1e9;
    for (int k = 0; k < 4; k++) {
        vec3 d = c - pal[k];
        if (dot(d, d) < bestD) { bestD = dot(d, d); best = pal[k]; }
    }
    return best;
}

void main(void) {
    findOrientation();
    // three panels, the same patch of wall, magnified: original, compressed, the difference times 4
    int panel = int(3.0 * gl_FragCoord.x / resolution.x);
    vec2 local = gl_FragCoord.xy - vec2(float(panel) * resolution.x / 3.0, 0.0);
    float zoom = floor(resolution.y / 160.0);                  // a patch 160 texels high
    ivec2 i = ivec2(floor(local / zoom)) + ivec2(int(8.0 * time), 300);
    vec3 a = stored(i), b = bc1(i), col;
    if (panel == 0) col = a;
    else if (panel == 1) col = b;
    else col = clamp(0.5 + 4.0 * (b - a), 0.0, 1.0);          // gray: no error
    if (min(abs(gl_FragCoord.x - resolution.x / 3.0), abs(gl_FragCoord.x - 2.0 * resolution.x / 3.0)) < 1.5) col = vec3(1.0);
    fragColor = vec4(col, 1.0);                                 // these are already screen numbers
}
