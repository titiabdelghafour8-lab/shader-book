#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;
out vec4 fragColor;

const vec3 NIGHT = vec3(0.03, 0.05, 0.12);
const mat3 INK = mat3(0.00, 0.14, 0.42,      // color of 1 - u
                      2.00, 0.90, -0.20,     // color of v
                      0.05, 0.16, 0.02);     // color of the light

float hash21(vec2 p) {
    highp uvec2 v = uvec2(ivec2(floor(p)));
    for (int i = 0; i < 3; i++) {
        v.x += v.y * 1664525u + 1013904223u;
        v.y += v.x * 1664525u;
        v ^= v >> 16u;
    }
    return float(v.x >> 8u) / 16777216.0;
}
vec2 before(float x, float y) {              // (1 - u, v) near here
    vec2 q = fract((gl_FragCoord.xy + vec2(x, y)) / resolution);
    return (inverse(INK) * (texture(prevFrame, q).rgb - NIGHT)).xy;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec2 s = before(0.0, 0.0);
    vec2 e = before(1.0, 0.0), w = before(-1.0, 0.0);
    vec2 n = before(0.0, 1.0), o = before(0.0, -1.0);
    vec2 lap = 0.2 * (e + w + n + o) - s
             + 0.05 * (before(1.0, 1.0) + before(-1.0, 1.0)
                     + before(1.0, -1.0) + before(-1.0, -1.0));
    vec2 a = abs(p), b = 0.7071068 * abs(vec2(p.x + p.y, p.x - p.y));
    float star = step(min(max(a.x, a.y), max(b.x, b.y)), 0.62);
    vec2 law = mix(vec2(0.030, 0.062), vec2(0.062, 0.061), star);

    float u = 1.0 - s.x, v = s.y, react = u * v * v;
    u += -lap.x + law.x * (1.0 - u) - react;
    v += 0.5 * lap.y - (law.x + law.y) * v + react;

    if (time < 0.1) {
        vec2 m = abs(p);
        m = vec2(max(m.x, m.y), min(m.x, m.y));
        v = 0.5 * step(hash21(floor(24.0 * m)), 0.12);
        u = 1.0 - v;
    }
    u = clamp(u, 0.0, 1.0), v = clamp(v, 0.0, 0.45);
    float light = clamp(5.0 * (w.y - e.y + o.y - n.y), -1.0, 1.0);
    light *= smoothstep(0.1, 0.3, v);        // from the top right
    fragColor = vec4(NIGHT + INK * vec3(1.0 - u, v, light), 1.0);
}
