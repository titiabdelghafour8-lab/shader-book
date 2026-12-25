#version 150
uniform float time;
uniform vec2 resolution;
uniform vec3 spectrum;
uniform sampler2D spectrumTex;
out vec4 fragColor;

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    p -= 0.15 * vec2(sin(0.5 * time), cos(0.37 * time));
    float r = length(p) + 0.001;
    float z = 0.7 / r;                       // how deep this wall is
    float x = abs(atan(p.x, -p.y)) / 3.1415927;      // 0 low, 1 high

    // panels: 24 around each side, and rings that fly toward us
    vec2 g = vec2(24.0 * x, 3.0 * z + 4.0 * time);
    vec2 cell = floor(g), q = abs(fract(g) - 0.5);
    vec2 at = vec2((cell.x + 0.5) / 24.0, 0.5);
    float level = texture(spectrumTex, at).r;

    vec2 soft = fwidth(vec2(24.0 * x, 3.0 * z)) + 0.001;
    vec2 e = smoothstep(vec2(0.42) + soft, vec2(0.42) - soft, q);
    float beat = 0.5 + 0.5 * cos(2.0944 * cell.y);  // 1 ring in 3
    vec3 ink = palette(1.10 - 0.46 * x);
    vec3 col = ink * e.x * e.y * (0.10 + level * (0.8 + 2.2 * beat));
    col *= exp(-0.35 * z);                           // fog
    col += vec3(1.0, 0.6, 0.25) * (0.02 + 0.10 * spectrum.x) / r;
    fragColor = vec4(col, 1.0);
}
