#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// a color with its coverage, premultiplied: (r a, g a, b a, a)
vec4 disc(vec2 p, vec2 c, vec3 col, float a) {
    float k = a * (1.0 - smoothstep(0.38, 0.4, length(p - c)));
    return vec4(col * k, k);
}
// x in front of y: x, plus what x lets through of y
vec4 over(vec4 x, vec4 y) { return x + (1.0 - x.a) * y; }

void main(void) {
    int panel = int(3.0 * gl_FragCoord.x / resolution.x);
    vec2 p = (gl_FragCoord.xy - vec2((float(panel) + 0.5) * resolution.x / 3.0, 0.5 * resolution.y)) / resolution.y * 2.2;
    float s = 0.25 + 0.05 * sin(time);
    vec4 A = disc(p, vec2(0.0, s), vec3(1.0, 0.15, 0.1), 0.6);
    vec4 B = disc(p, vec2(-0.87 * s, -0.5 * s), vec3(0.1, 0.9, 0.2), 0.6);
    vec4 C = disc(p, vec2(0.87 * s, -0.5 * s), vec3(0.15, 0.3, 1.0), 0.6);
    vec4 layers;
    if (panel == 0) layers = over(over(A, B), C);         // (A over B) over C
    else if (panel == 1) layers = over(A, over(B, C));    // A over (B over C): the same
    else layers = over(over(C, B), A);                    // C over B over A: not the same
    vec3 col = layers.rgb + (1.0 - layers.a) * pow(vec3(0.05, 0.06, 0.1), vec3(2.2));   // over the background
    if (min(abs(gl_FragCoord.x - resolution.x / 3.0), abs(gl_FragCoord.x - 2.0 * resolution.x / 3.0)) < 1.5) col = vec3(1.0);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
