#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float segment(vec2 p, vec2 a, vec2 b) {
    vec2 u = b - a;
    float t = clamp(dot(p - a, u) / dot(u, u), 0.0, 1.0);
    return length(p - a - t * u);
}
float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0);
    return min(a, b) - h * h / (4.0 * k);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;

    float tap = segment(p, vec2(-3.0, 0.7), vec2(0.0, 0.7)) - 0.13;
    tap = min(tap, segment(p, vec2(0.0, 0.7), vec2(0.0, 0.5)) - 0.13);
    float water = p.y + 0.6;                  // a half-plane
    float f = fract(0.35 * time);         // one fall, again and again
    // the drop grows, starting from a negative radius
    float r = mix(-0.2, 0.13, smoothstep(0.0, 0.4, f));
    float drop = length(p - vec2(0.0, 0.6 - 1.7 * f * f)) - r;
    float d = smin(min(tap, water), drop, 0.3);

    float glow = exp(-5.0 * max(d, 0.0));
    vec3 col = vec3(0.02, 0.05, 0.10) + vec3(0.05, 0.25, 0.30) * glow;
    vec3 liquid = mix(vec3(0.75, 1.0, 0.95), vec3(0.0, 0.35, 0.55),
                      smoothstep(0.0, 0.13, -d));
    col = mix(liquid, col, smoothstep(-px, px, d));
    fragColor = vec4(col, 1.0);
}
