#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float STEPS = 400.0;

vec2 cmul(vec2 a, vec2 b) {
    return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.6 / resolution.y;            // one pixel, in z
    vec2 z = 1.3 * p;
    vec2 c = vec2(-0.8, 0.156);
    vec2 dz = vec2(1.0, 0.0);                 // the derivative

    float n;
    for (n = 0.0; n < STEPS; n += 1.0) {
        if (length(z) > 100.0) break;
        dz = 2.0 * cmul(z, dz);
        z = cmul(z, z) + c;
    }

    float r = length(z);
    float d = n < STEPS ? r * log(r) / length(dz) : 0.0;
    float ink = 1.0 - smoothstep(0.0, 1.5 * px, d);
    float level = abs(fract(4.0 * log2(d) - 0.5 * time) - 0.5);
    float line = 0.25 * smoothstep(0.35, 0.45, level);
    line *= smoothstep(4.0 * px, 20.0 * px, d);   // too fine to draw
    vec3 paper = vec3(0.96, 0.93, 0.87) - line;
    fragColor = vec4(mix(paper, vec3(0.08, 0.10, 0.25), ink), 1.0);
}
