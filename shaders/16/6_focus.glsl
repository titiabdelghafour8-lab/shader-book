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
uniform sampler2D depth;        // the picture textures/lake_depth.png: distance / 200 in 16 bits, red then green

// Depth of field. The focus moves from the near hill to the mountains and back. A point at distance d
// is drawn as a disk whose radius grows with |1/d - 1/focus|: its circle of confusion.
float distanceAt(vec2 px) {
    ivec2 size = textureSize(depth, 0);
    vec2 uv = px / resolution;
    ivec2 t = clamp(ivec2(uv.x * float(size.x), (1.0 - uv.y) * float(size.y)), ivec2(0), size - 1);
    vec2 rg = texelFetch(depth, t, 0).rg;
    return 200.0 * (rg.r + rg.g / 255.0);
}
const float K = 70.0, MAXR = 12.0;            // the lens: radius in photo pixels = K |1/d - 1/focus|
float cocAt(float d, float focus) { return min(K * abs(1.0 / d - 1.0 / focus), MAXR); }

void main(void) {
    float s = resolution.y / 512.0;
    float focus = exp(mix(log(9.0), log(70.0), 0.5 - 0.5 * cos(0.5 * time)));
    vec2 p = gl_FragCoord.xy;
    float dp = distanceAt(p), cp = cocAt(dp, focus);
    // Gather: look at points around p, out to the largest disk. A point counts if its own disk reaches p.
    // A point behind p counts only as far as p's own disk reaches: a sharp object hides what is behind it.
    float w0 = 1.0 / max(cp * cp, 1.0);          // p itself always counts
    vec3 sum = w0 * photoAt(p); float total = w0;
    float spin = 6.2832 * fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
    for (int k = 0; k < 96; k++) {
        float r = MAXR * sqrt((float(k) + 0.5) / 96.0), a = 2.39996 * float(k) + spin;   // a sunflower spiral
        vec2 q = p + s * r * vec2(cos(a), sin(a));
        float dq = distanceAt(q), cq = cocAt(dq, focus);
        float reach = dq > dp ? min(cq, cp) : cq;
        float w = clamp(reach - r + 0.5, 0.0, 1.0) / max(reach * reach, 1.0);   // a wide disk spreads its light thin
        sum += w * photoAt(q);
        total += w;
    }
    vec3 col = sum / total;
    fragColor = vec4(show(col), 1.0);
}
