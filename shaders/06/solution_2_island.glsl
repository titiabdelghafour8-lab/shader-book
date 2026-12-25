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

float height(vec2 p) {
    return 0.45 - 0.7 * dot(p, p) + 0.9 * fbm(1.3 * p + 4.0);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    p.x *= 0.75;
    float h = height(p);

    // the sea, with a line at each multiple of 0.1
    vec3 deep    = vec3(0.03, 0.16, 0.33);
    vec3 shallow = vec3(0.20, 0.62, 0.68);
    vec3 col = mix(deep, shallow, smoothstep(-0.6, 0.0, h));
    float line = abs(fract(10.0 * h + 0.5) - 0.5);
    col += 0.10 * (1.0 - smoothstep(0.0, 0.12, line));

    // the land, from the beach to the snow
    vec3 land = vec3(0.90, 0.82, 0.60);
    land = mix(land, vec3(0.45, 0.62, 0.28), smoothstep(0.04, 0.07, h));
    land = mix(land, vec3(0.20, 0.42, 0.22), smoothstep(0.18, 0.30, h));
    land = mix(land, vec3(0.48, 0.44, 0.40), smoothstep(0.40, 0.50, h));
    land = mix(land, vec3(0.97, 0.98, 1.00), smoothstep(0.58, 0.64, h));
    land *= 1.0 + 3.0 * (h - height(p + vec2(-0.02, 0.02)));    // sun

    fragColor = vec4(mix(col, land, smoothstep(0.0, 0.01, h)), 1.0);
}
