#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    float r = length(p);

    // turns since the beam passed this pixel: 0 = just now
    float turn = atan(p.y, p.x) / 6.2831853;
    float age = fract(turn + 0.25 * time);

    float beam = exp(-5.0 * age);
    float ring = abs(fract(4.0 * r + 0.5) - 0.5) / 4.0;   // to the nearest circle
    float grid = 1.0 - smoothstep(px, 2.0 * px, ring);

    float light = 0.04 + 0.8 * beam + 0.35 * grid;
    light *= 1.0 - smoothstep(0.9, 0.9 + 2.0 * px, r);      // round screen
    fragColor = vec4(light * vec3(0.2, 1.0, 0.45), 1.0);
}
