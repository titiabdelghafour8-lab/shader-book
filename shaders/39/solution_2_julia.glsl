#version 150
uniform float time;
uniform vec2 resolution;
uniform vec4 mouse;              // KodeLife: Mouse Simple, vec4, Drag + Start, in pixels
out vec4 fragColor;

// Medium: the Mandelbrot set near c = i (left) and the Julia set of z^2 + i near z = i (right), both at
// the same zoom, 1000. Tan Lei proved that, zoomed in far enough, the two look the same up to a fixed
// complex factor: a scale (of size sqrt(5)/2) and a turn. The view turns with the zoom as in 4_zoom.
vec2 cmul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }
vec3 palette(float n) { return 0.5 + 0.5 * cos(6.2831853 * (0.04 * n + vec3(0.0, 0.15, 0.3))); }
void main(void) {
    float half_ = 0.5 * resolution.x;
    bool right = gl_FragCoord.x > half_;
    vec2 uv = (vec2(mod(gl_FragCoord.x, half_), gl_FragCoord.y) - 0.5 * vec2(half_, resolution.y)) / (0.5 * resolution.y);
    float s = log(1000.0) + 2.0 * sin(0.2 * time);             // zoom between about 135 and 7400
    float L = log(4.0 * sqrt(2.0)), ang = -s / L * 0.7853982;
    vec2 d = 1.6 * exp(-s) * vec2(cos(ang) * uv.x - sin(ang) * uv.y, sin(ang) * uv.x + cos(ang) * uv.y);
    vec2 c = right ? vec2(0.0, 1.0) : vec2(0.0, 1.0) + d;      // Julia: c fixed at i; Mandelbrot: c moves
    vec2 z = right ? vec2(0.0, 1.0) + d : vec2(0.0);           // Julia: z starts at the pixel; Mandelbrot: at 0
    vec3 col = vec3(0.0);
    for (int n = 0; n < 400; n++) {
        z = cmul(z, z) + c;
        if (dot(z, z) > 65536.0) { col = palette(float(n) + 1.0 - log2(log(length(z)))); break; }
    }
    if (abs(gl_FragCoord.x - half_) < 1.0) col = vec3(1.0);
    fragColor = vec4(col, 1.0);
}
