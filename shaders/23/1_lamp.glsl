#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// A small lamp above a floor, seen from above. A floor point at distance r from the lamp gets light
// I cos(theta) / r^2: farther, and more slanted. Lines: every halving of the light. Below, the light
// along the line through the middle, with its formula, h I / (h^2 + x^2)^(3/2). The lamp moves up and down.
void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y * 3.0;      // meters
    float h = 1.25 + 0.75 * sin(0.5 * time);                                 // the lamp's height
    float r2 = dot(p, p) + h * h;
    float E = h / (r2 * sqrt(r2));                                           // cos(theta) / r^2, with I = 1
    float E0 = 1.0 / (h * h);                                                // straight below
    float level = log2(E0 / E);                                              // halvings from the brightest
    vec3 col = vec3(pow(clamp(E / E0, 0.0, 1.0), 1.0 / 2.2)) * vec3(1.0, 0.95, 0.85);
    float px = 6.0 / resolution.y;
    float lw = fwidth(level);
    col = mix(col, vec3(0.85, 0.3, 0.2), (1.0 - smoothstep(0.0, 1.5 * lw, abs(fract(level + 0.5) - 0.5))) * step(0.5, level));
    // the profile, in the lower part of the picture
    float y0 = -2.6, scale = 2.0;
    float curve = y0 + scale * (h / pow(p.x * p.x + h * h, 1.5)) / E0;
    if (p.y < y0 + scale + 0.1 && abs(p.y - curve) < 1.5 * px) col = vec3(0.15, 0.3, 0.7);
    if (abs(p.y - y0) < 0.5 * px) col = vec3(0.4);
    fragColor = vec4(col, 1.0);
}
