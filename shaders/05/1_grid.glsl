#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

vec2 cmul(vec2 a, vec2 b) {
    return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x);
}
vec2 cdiv(vec2 a, vec2 b) {
    return cmul(a, vec2(b.x, -b.y)) / dot(b, b);
}
vec2 cexp(vec2 z) { return exp(z.x) * vec2(cos(z.y), sin(z.y)); }
vec2 clog(vec2 z) { return vec2(log(length(z)), atan(z.y, z.x)); }

vec2 f(vec2 z) { return cmul(z, z); }         // the map to look at

void main(void) {
    vec2 z = 1.5 * (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 3.0 / resolution.y;            // one pixel, in z

    vec2 w = f(z);
    float s = length(f(z + vec2(px, 0.0)) - w);       // one pixel, in w

    // paint the plane of w: a grid, the unit disc, a dot at w = 1
    vec2 d = abs(fract(2.0 * w + 0.5) - 0.5) / 2.0;   // to the lines
    float grid = 1.0 - smoothstep(s, 2.5 * s, min(d.x, d.y));
    float disc = 1.0 - smoothstep(1.0 - s, 1.0 + s, length(w));
    float r = length(w - vec2(1.0, 0.0));
    float spot = 1.0 - smoothstep(0.13 - s, 0.13 + s, r);

    vec3 col = vec3(0.05, 0.07, 0.17);
    col = mix(col, vec3(0.10, 0.27, 0.50), disc);
    col = mix(col, vec3(0.75, 0.85, 1.00), 0.8 * grid);
    col = mix(col, vec3(1.00, 0.60, 0.15), spot);
    fragColor = vec4(col, 1.0);
}
