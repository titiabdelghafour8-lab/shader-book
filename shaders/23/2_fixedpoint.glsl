#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// The light in a room with one number: x = e + rho x. Start from x0 = 0 (no bounce yet) and apply
// T(x) = e + rho x again and again. Each step goes up to the line y = T(x), then across to y = x:
// a staircase that climbs to where the lines cross, x* = e / (1 - rho). rho goes from 0.3 to 0.9;
// near 1 the steps get small, and many bounces are needed.
float segment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}
void main(void) {
    vec2 uv = (gl_FragCoord.xy - vec2(0.5 * (resolution.x - 0.84 * resolution.y), 0.08 * resolution.y)) / (0.84 * resolution.y);   // a centered square
    float rho = 0.6 - 0.3 * cos(0.3 * time), e = 0.09;
    float xs = e / (1.0 - rho);
    float s = 1.0 / max(xs * 1.25, 0.5);                // zoom so that x* fits
    vec2 p = uv / s;
    float px = 1.0 / (0.84 * resolution.y * s);
    vec3 col = vec3(0.97, 0.96, 0.93);
    if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) { fragColor = vec4(col, 1.0); return; }
    col = mix(col, vec3(0.6), smoothstep(1.5 * px, 0.5 * px, abs(p.y - p.x)));                    // y = x
    col = mix(col, vec3(0.2, 0.35, 0.8), smoothstep(2.0 * px, 0.8 * px, abs(p.y - (e + rho * p.x)) / sqrt(1.0 + rho * rho)));   // y = T(x)
    float x = 0.0;
    for (int n = 0; n < 40; n++) {                       // the staircase
        float y = e + rho * x;
        float d = min(segment(p, vec2(x, x), vec2(x, y)), segment(p, vec2(x, y), vec2(y, y)));
        col = mix(col, vec3(0.9, 0.45, 0.15), smoothstep(2.0 * px, 0.8 * px, d));
        x = y;
    }
    col = mix(col, vec3(0.1), smoothstep(5.0 * px, 3.0 * px, length(p - vec2(xs))));
    fragColor = vec4(col, 1.0);
}
