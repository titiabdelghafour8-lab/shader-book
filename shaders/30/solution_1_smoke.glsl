#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;
out vec4 fragColor;

const float KEEP = 0.992, RISE = 0.006, WIND = 0.003;

float hash21(vec2 p) {
    highp uvec2 v = uvec2(ivec2(floor(p)));
    for (int i = 0; i < 3; i++) {
        v.x += v.y * 1664525u + 1013904223u;
        v.y += v.x * 1664525u;
        v ^= v >> 16u;
    }
    return float(v.x >> 8u) / 16777216.0;
}
float corner(vec2 c, vec2 v) {
    float a = 6.2831853 * hash21(c);
    return dot(vec2(cos(a), sin(a)), v);
}
float noise(vec2 p) {
    vec2 c = floor(p), f = p - c;
    vec2 s = f * f * (3.0 - 2.0 * f);
    vec2 X = vec2(1.0, 0.0), Y = vec2(0.0, 1.0);
    vec2 D = vec2(1.0, 1.0);
    float low  = mix(corner(c, f),         corner(c + X, f - X), s.x);
    float high = mix(corner(c + Y, f - Y), corner(c + D, f - D), s.x);
    return 1.4142135 * mix(low, high, s.y);
}
vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec2 look = 2.5 * p - vec2(0.0, 0.7 * time);     // rising air
    vec2 X = vec2(0.01, 0.0), Y = vec2(0.0, 0.01);
    vec2 wind = vec2(noise(look + Y) - noise(look - Y),
                     noise(look - X) - noise(look + X)) / 0.02;
    vec2 q = p - vec2(0.0, RISE) - WIND * wind;      // read upstream
    vec2 uv = 0.5 + 0.5 * q * resolution.y / resolution;
    vec3 col = KEEP * texture(prevFrame, uv).rgb;

    for (int i = 0; i < 3; i++) {                    // three candles
        float k = float(i);
        vec2 pen = vec2(0.8 * (k - 1.0) + 0.1 * sin(time + k), -0.8);
        float mask = 1.0 - smoothstep(0.02, 0.14, length(p - pen));
        col = max(col, palette(0.45 + 0.12 * k + 0.05 * time) * mask);
    }
    fragColor = vec4(col, 1.0);
}
