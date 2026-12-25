#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float pnorm(vec2 p, float n) {
    p = abs(p);
    return pow(pow(p.x, n) + pow(p.y, n), 1.0 / n);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    float ns[5] = float[5](50.0, 4.0, 2.0, 1.0, 0.5);
    vec3 cs[5] = vec3[5](vec3(0.17, 0.20, 0.45), vec3(0.20, 0.42, 0.62),
        vec3(0.93, 0.45, 0.30), vec3(1.0, 0.70, 0.36), vec3(1.0, 0.93, 0.75));
    vec3 col = vec3(0.05, 0.06, 0.15);
    for (int i = 0; i < 5; i++)
        col = mix(col, cs[i], 1.0 - smoothstep(-px, px, pnorm(p, ns[i]) - 0.85));
    fragColor = vec4(col, 1.0);
}
