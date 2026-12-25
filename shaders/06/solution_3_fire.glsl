#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// two random numbers in [0, 1) for each cell of side 1
vec2 hash22(vec2 p) {
    highp uvec2 v = uvec2(ivec2(floor(p)));
    for (int i = 0; i < 3; i++) {
        v.x += v.y * 1664525u + 1013904223u;
        v.y += v.x * 1664525u;
        v ^= v >> 16u;
    }
    return vec2(v >> 8u) / 16777216.0;   // 24 bits, over 2^24
}
float hash21(vec2 p) { return hash22(p).x; }

// the slope at corner c, seen from the point c + v
float corner(vec2 c, vec2 v) {
    float a = 6.2831853 * hash21(c);
    return dot(vec2(cos(a), sin(a)), v);
}
// gradient noise, between -1 and 1, equal to 0 at every corner
float noise(vec2 p) {
    vec2 c = floor(p), f = p - c;
    vec2 s = f * f * (3.0 - 2.0 * f);
    vec2 X = vec2(1.0, 0.0), Y = vec2(0.0, 1.0);
    vec2 D = vec2(1.0, 1.0);
    float low  = mix(corner(c, f),         corner(c + X, f - X), s.x);
    float high = mix(corner(c + Y, f - Y), corner(c + D, f - D), s.x);
    return 1.4142135 * mix(low, high, s.y);
}

// six octaves: each one twice as fine and half as strong
float fbm(vec2 p) {
    float sum = 0.0, a = 0.5;
    for (int k = 0; k < 6; k++) {
        sum += a * noise(p);
        p = mat2(1.6, 1.2, -1.2, 1.6) * p + 7.3;  // turn, zoom by 2
        a *= 0.5;
    }
    return sum;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float y = 0.5 + 0.5 * p.y;               // 0 at the bottom

    // the fire rises, and the plane is bent more and more on the way up
    vec2 q = vec2(1.5 * p.x, p.y - 1.6 * time);
    float bend = fbm(q + vec2(0.0, -0.5 * time));
    float n = fbm(vec2(2.0, 0.9) * q + 1.2 * bend);

    // heat: strong at the bottom center, eaten away by noise higher up
    float heat = 1.15 - 1.2 * y - 0.35 * p.x * p.x;
    heat += (0.4 + 1.3 * y) * n;
    heat = clamp(heat, 0.0, 1.0);

    // red comes first, then green, then blue
    vec3 col = vec3(1.4 * heat, 1.3 * pow(heat, 2.5), pow(heat, 8.0));
    fragColor = vec4(col * smoothstep(0.0, 0.35, heat), 1.0);
}
