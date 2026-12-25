#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}
float box(vec2 p, vec2 b) {
    vec2 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}
float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0);
    return min(a, b) - h * h / (4.0 * k);
}
float scene(vec2 p) {
    float d = abs(length(p) - 0.55) - 0.03;     // a ring
    vec2 reach = vec2(0.75 * resolution.x / resolution.y, 0.6);
    for (float i = 0.0; i < 6.0; i += 1.0) {
        vec2 phase = vec2(0.31, 0.47) * time + i * vec2(1.7, 2.6);
        float b = 0.03 * i;                     // disc to square
        float blob = box(p - reach * sin(phase), vec2(b)) - (0.2 - b);
        d = smin(d, blob, 0.4);
    }
    return d;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    float d = scene(p);

    float line = abs(fract(d / 0.06 - 0.5 * time) - 0.5) * 0.06;
    line = 1.0 - smoothstep(px, 2.5 * px, line);
    float light = 0.5 * exp(-6.0 * d) + 0.7 * line * exp(-1.2 * d);
    vec3 col = palette(0.8 * d + 0.1) * light;
    if (d < 0.0) col = palette(0.55 - 2.0 * d) * (0.15 - 3.0 * d);
    // the neon tube, along d = 0
    col += vec3(1.0, 0.8, 0.6) * 0.006 / (abs(d) + 0.004);
    fragColor = vec4(col, 1.0);
}
