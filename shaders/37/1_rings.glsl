#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// One small shader, to translate into four other languages: rings that move outward, petals that turn.
// Its one trap is mod: the rings use mod(8r - 2t, 1), whose argument turns negative as time goes on.
void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float r = length(p), a = atan(p.y, p.x);
    float rings = mod(8.0 * r - 2.0 * time, 1.0);                  // 0..1 across each ring
    float petals = 0.5 + 0.5 * cos(6.0 * a + 4.0 * r - time);
    float band = smoothstep(0.35, 0.45, abs(rings - 0.5));          // a thin dark line between rings
    vec3 col = mix(vec3(0.12, 0.16, 0.35), vec3(1.0, 0.62, 0.25), petals * exp(-1.2 * r));
    col *= 1.0 - 0.6 * band;
    fragColor = vec4(col, 1.0);
}
