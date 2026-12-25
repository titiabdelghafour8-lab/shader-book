#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float scene(vec2 p) {
    float a = length(p - vec2(-0.3, 0.0)) - 0.45;
    float b = length(p - vec2( 0.3, 0.0)) - 0.45;
    return min(a, b);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;

    float d = scene(p);
    vec3 col = d < 0.0 ? vec3(1.0, 0.8, 0.5) : vec3(0.12, 0.15, 0.4);
    col = mix(vec3(1.0), col, smoothstep(2.0 * px, 4.0 * px, abs(d)));

    // a walker, and the bubble it believes to be free
    vec2 m = vec2(1.2 * sin(0.4 * time), 0.7 * cos(0.6 * time));
    float e = length(p - m) - abs(scene(m));
    vec3 pink = vec3(1.0, 0.25, 0.45);
    col = mix(col, pink, 0.35 * (1.0 - smoothstep(-px, px, e)));
    col = mix(pink, col, smoothstep(px, 3.0 * px, abs(e)));
    col = mix(pink, col, smoothstep(6.0 * px, 8.0 * px, length(p - m)));
    fragColor = vec4(col, 1.0);
}
