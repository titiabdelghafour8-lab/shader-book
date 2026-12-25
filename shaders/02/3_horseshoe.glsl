#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// the pure colors, from 380 nm (blue end) to 700 nm (red end): the official CIE 1931 table
const int N = 29;
const vec2 LOCUS[N] = vec2[N](
    vec2(0.1741, 0.0050), vec2(0.1644, 0.0109), vec2(0.1566, 0.0177), vec2(0.1440, 0.0297),
    vec2(0.1355, 0.0399), vec2(0.1241, 0.0578), vec2(0.1096, 0.0868), vec2(0.0913, 0.1327),
    vec2(0.0687, 0.2007), vec2(0.0454, 0.2950), vec2(0.0235, 0.4127), vec2(0.0082, 0.5384),
    vec2(0.0039, 0.6548), vec2(0.0139, 0.7502), vec2(0.0389, 0.8120), vec2(0.0743, 0.8338),
    vec2(0.1142, 0.8262), vec2(0.1547, 0.8059), vec2(0.2296, 0.7543), vec2(0.3016, 0.6923),
    vec2(0.3731, 0.6245), vec2(0.4441, 0.5547), vec2(0.5125, 0.4866), vec2(0.5752, 0.4242),
    vec2(0.6270, 0.3725), vec2(0.6658, 0.3340), vec2(0.6915, 0.3083), vec2(0.7190, 0.2809),
    vec2(0.7347, 0.2653));
//  380 440 450 460 465 470 475 480 485 490 495 500 505 510 515
//  520 525 530 540 550 560 570 580 590 600 610 620 640 700 nm

const mat3 XYZ_TO_RGB = mat3( 3.2410, -0.9692,  0.0556,
                             -1.5374,  1.8760, -0.2040,
                             -0.4986,  0.0416,  1.0570);
vec3 encode(vec3 c) {
    c = clamp(c, 0.0, 1.0);
    return mix(12.92 * c, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}
float segment(vec2 p, vec2 a, vec2 b) {      // distance to a segment, chapter 3
    vec2 u = b - a;
    float t = clamp(dot(p - a, u) / dot(u, u), 0.0, 1.0);
    return length(p - a - t * u);
}

void main(void) {
    // c = (x, y): the screen shows x from -0.43 to 1.17 and y from -0.03 to 0.87
    float px = 1.0 / resolution.y;
    vec2 q = (gl_FragCoord.xy - 0.5 * resolution) / resolution.y;
    vec2 c = 0.9 * q + vec2(0.37, 0.42);
    float e = 0.9 * px;                      // one pixel, in (x, y)

    // inside the curve? Count how many edges a ray to the right crosses: odd means inside
    bool inside = false;
    float near = 1e9;
    for (int i = 0; i < N; i++) {
        vec2 a = LOCUS[i], b = LOCUS[(i + 1) % N];       // the last edge closes the curve
        if ((a.y > c.y) != (b.y > c.y) && c.x < a.x + (c.y - a.y) * (b.x - a.x) / (b.y - a.y))
            inside = !inside;
        near = min(near, segment(c, a, b));
    }

    vec3 col = vec3(0.02);
    if (inside) {                            // a color that some light has
        vec3 rgb = XYZ_TO_RGB * vec3(c.x / c.y, 1.0, (1.0 - c.x - c.y) / c.y);
        bool shown = min(rgb.r, min(rgb.g, rgb.b)) >= 0.0;
        rgb = max(rgb, 0.0);
        rgb /= max(rgb.r, max(rgb.g, rgb.b));
        col = shown ? rgb : 0.25 * rgb;      // dark: the screen can't show it
    }
    // the triangle of the three lamps of an sRGB screen
    vec2 R = vec2(0.64, 0.33), G = vec2(0.30, 0.60), B = vec2(0.15, 0.06);
    float tri = min(segment(c, R, G), min(segment(c, G, B), segment(c, B, R)));
    col = mix(col, vec3(1.0), 1.0 - smoothstep(e, 2.0 * e, tri));
    col = mix(col, vec3(0.7), 1.0 - smoothstep(e, 2.0 * e, near));
    col = mix(col, vec3(0.0), 1.0 - smoothstep(2.0 * e, 3.0 * e, length(c - vec2(0.3127, 0.3290))));
    fragColor = vec4(encode(col), 1.0);
}
