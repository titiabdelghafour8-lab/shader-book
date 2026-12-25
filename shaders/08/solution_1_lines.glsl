#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    // log-polar spirals: f is constant along each curve we want to draw
    float f = 6.0 * atan(p.y, p.x) / 6.2831853 + 2.0 * log(length(p)) - 0.3 * time;
    float g = abs(fract(f + 0.5) - 0.5);      // how far f is from the nearest integer
    float line;
    if (p.x < 0.0) {
        line = 1.0 - smoothstep(0.02, 0.04, g);          // left: a fixed width, in units of f
    } else {
        float w = fwidth(f);                             // how much f changes over one pixel
        line = 1.0 - smoothstep(0.5 * w, 1.5 * w, g);    // right: one pixel wide, everywhere
    }
    vec3 col = mix(vec3(0.07, 0.08, 0.12), vec3(1.0, 0.75, 0.35), line);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
