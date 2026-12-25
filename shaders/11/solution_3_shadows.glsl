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
const int LAYERS = 32;

// march the view ray down into the wall until it is below the height map; return where it hits
vec2 parallax(vec2 uv, vec3 v, float lod) {                 // v: toward the eye, in the wall's frame
    vec2 step = -v.xy / v.z * DEPTH / float(LAYERS);        // the sideways move per layer of depth
    float d = 0.0, layer = 1.0 / float(LAYERS);             // depth below the top, from 0 to 1
    float h = heightTrilinear(uv, lod), prevGap = 1.0 - h;
    for (int k = 0; k < LAYERS; k++) {
        float gap = (1.0 - h) - d;                          // > 0: still above the surface
        if (gap <= 0.0) {                                   // crossed: go back to where the gap was 0
            float f = gap / (gap - prevGap);
            return uv - f * step;
        }
        prevGap = gap;
        uv += step; d += layer;
        h = heightTrilinear(uv, lod);
    }
    return uv;
}

// from the point where the eye ray hit, walk toward the light: is any of the wall above that path?
float shadow(vec2 uv, vec3 l, float lod) {  // l: toward the light, in the wall's frame
    float d = 1.0 - heightTrilinear(uv, lod);                  // our depth below the top
    if (l.z <= 0.0) return 0.0;              // the light is behind the wall
    vec2 step = l.xy / l.z * DEPTH / float(LAYERS);
    float lit = 1.0;
    for (int k = 0; k < LAYERS; k++) {
        d -= 1.0 / float(LAYERS);            // the path rises one layer
        if (d <= 0.0) break;                 // above everything: nothing can hide the light
        uv += step;
        float above = (1.0 - heightTrilinear(uv, lod)) - d;  // < 0: the wall here is higher than the path
        lit = min(lit, clamp(1.0 + 20.0 * above, 0.0, 1.0)); // soften the edge a little
    }
    return lit;
}

void main(void) {
    findOrientation();
    // each half of the screen shows the same view: a camera beside a wall, the plane z = 0, looking along it
    bool right = gl_FragCoord.x > 0.5 * resolution.x;
    vec2 q = (gl_FragCoord.xy - vec2(right ? 0.75 : 0.25, 0.5) * resolution) / resolution.y * 2.0;
    vec3 eye = vec3(0.15 * time, 0.3, 0.3);
    vec3 f = normalize(vec3(1.0, 0.0, -0.55));                 // forward: along the wall, and toward it
    vec3 r = normalize(cross(f, vec3(0.0, 1.0, 0.0)));         // right
    vec3 u = cross(r, f);                                       // up
    vec3 dir = normalize(1.2 * f + q.x * r + q.y * u);
    float t = eye.z / max(-dir.z, 1e-4);                        // where the ray meets the wall
    vec2 uv = eye.xy + t * dir.xy;
    float lod = levelOf(uv);
    uv = parallax(uv, -dir, lod);                               // both halves: parallax. Right: also shadows
    vec3 n = bumpNormal(uv, lod);
    vec3 l = normalize(vec3(cos(0.5 * time), 0.6 * sin(0.5 * time), 0.25));   // a low sun, going round
    float s = right ? shadow(uv, l, lod) : 1.0;
    vec3 col = colorTrilinear(uv, lod) * (0.04 + 1.5 * s * max(dot(n, l), 0.0));
    col = mix(col, pow(vec3(0.05, 0.06, 0.1), vec3(2.2)), smoothstep(-0.03, 0.0, dir.z));   // past the wall: night
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.5) col = vec3(1.0);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
