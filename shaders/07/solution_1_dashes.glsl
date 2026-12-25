#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float W = 0.035;                       // half the width of the pen
const float PERIOD = 0.16;                   // a dash and a gap
const float DASH = 0.09;

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    float d = 1e9, s = 0.0;                  // distance, and how far along the pen has gone there
    float walked = 0.0;                      // length of the path before the current segment
    vec2 prev;
    for (int i = 0; i <= 10; i++) {
        float a = 6.2831853 * float(i) / 10.0 + 1.5707963;
        float r = (i % 2 == 0) ? 0.8 : 0.32;
        vec2 q = r * vec2(cos(a), sin(a));
        if (i > 0) {
            vec2 u = q - prev;
            float L = length(u);
            float t = clamp(dot(p - prev, u) / (L * L), 0.0, 1.0);
            float dd = length(p - prev - t * u);
            if (dd < d) { d = dd; s = walked + t * L; }
            walked += L;
        }
        prev = q;
    }
    float on = step(fract((s - 0.1 * time) / PERIOD), DASH / PERIOD);   // marching dashes
    vec3 col = vec3(0.07, 0.08, 0.12);
    col = mix(col, vec3(1.0, 0.72, 0.3), on * (1.0 - smoothstep(W - px, W + px, d)));
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
