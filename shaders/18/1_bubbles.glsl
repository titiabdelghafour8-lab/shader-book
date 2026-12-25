#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float circle(vec2 p, float r) {
    return length(p) - r;
}
float box(vec2 p, vec2 b) {
    vec2 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}
float map(vec2 p) {
    float d = p.y + 0.8;                          // the ground
    d = min(d, circle(p - vec2(0.05, 0.25), 0.3));
    return min(d, box(p - vec2(1.1, -0.4), vec2(0.25, 0.4)));
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    float d = map(p);
    vec3 col = d < 0.0 ? vec3(1.0, 0.8, 0.5) : vec3(0.12, 0.15, 0.4);

    vec3 pink = vec3(1.0, 0.25, 0.45);
    vec2 ro = vec2(-1.55, -0.1);                  // the eye
    float a = -0.12 + 0.35 * sin(0.4 * time);     // where it looks
    vec2 rd = vec2(cos(a), sin(a));

    float t = 0.0;
    for (int i = 0; i < 40; i++) {
        vec2 m = ro + t * rd;                     // here we are
        float r = map(m);                         // free around us
        if (r < 0.002 || t > 4.0) break;
        float e = length(p - m) - r;
        col = mix(pink, col, 0.87 + 0.13 * smoothstep(-px, px, e));
        col = mix(pink, col, smoothstep(px, 2.5 * px, abs(e)));
        float point = length(p - m);               // a white point
        col = mix(vec3(1.0), col, smoothstep(5.0*px, 7.0*px, point));
        t += r;                                   // jump
    }
    float along = clamp(dot(p - ro, rd), 0.0, t);
    float ray = length(p - ro - along * rd);
    col = mix(vec3(1.0), col, smoothstep(px, 2.0 * px, ray));
    fragColor = vec4(col, 1.0);
}
