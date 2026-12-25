#version 150
uniform float time;
uniform vec2 resolution;
uniform vec4 mouse;              // KodeLife: Mouse Simple, vec4, Drag + Start, in pixels
out vec4 fragColor;

// Hard: the Mandelbrot set in relief. Outside the set, G(c) = lim log|z_n| / 2^n is the real part of the
// holomorphic F(c) = lim log(z_n) / 2^n, so its gradient, as a complex number, is conj(F'(c)), which points
// along conj(z_n'/z_n), the same direction as u = z_n / z_n'. Use u/|u| as the slope of a surface, light it.
vec2 cmul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }
vec2 cdiv(vec2 a, vec2 b) { return vec2(a.x * b.x + a.y * b.y, a.y * b.x - a.x * b.y) / dot(b, b); }
void main(void) {
    vec2 uv = (gl_FragCoord.xy - 0.5 * resolution) / resolution.y;
    float zoom = exp(3.0 + 1.8 * sin(0.15 * time));
    vec2 c = vec2(-0.7436, 0.1318) + uv * 1.2 / zoom;
    vec2 z = vec2(0.0), dz = vec2(0.0);
    vec3 col = vec3(0.0);
    for (int n = 0; n < 500; n++) {
        dz = 2.0 * cmul(z, dz) + vec2(1.0, 0.0);               // z' = 2 z z' + 1, the derivative in c
        z = cmul(z, z) + c;
        if (dot(z, z) > 1e6) {
            vec2 u = normalize(cdiv(z, dz));                     // the slope's direction
            vec2 light = normalize(vec2(1.0, 1.0));
            float h = 1.5;                                       // how high the light stands
            float shade = clamp((dot(u, light) + h) / (1.0 + h), 0.0, 1.0);
            float sm = float(n) + 1.0 - log2(log(length(z)));
            vec3 base = 0.55 + 0.45 * cos(6.2831853 * (0.02 * sm + vec3(0.0, 0.1, 0.2)));
            col = base * shade;
            break;
        }
    }
    fragColor = vec4(col, 1.0);
}
