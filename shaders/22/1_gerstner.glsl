#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// A wave seen from the side. Each dot is a bit of water: it doesn't travel with the wave, it turns on a
// circle, smaller with depth. The surface is the curve of the dots that started at the top: a trochoid.
// The steepness k A grows from 0.2 to 0.97, where the crest is almost a sharp point, and back.
const float K = 2.0 * 3.14159265 / 4.0;          // a wave 4 m long
float steep(float t) { return 0.585 - 0.385 * cos(0.3 * t); }   // 0.2 to 0.97: at 1, the Newton steps below would fail

void main(void) {
    vec2 p = (gl_FragCoord.xy - vec2(0.0, 0.62 * resolution.y)) / resolution.y * 6.0;   // meters, surface at rest y = 0
    float A = steep(time) / K, w = sqrt(9.81 * K), t = time;
    // the surface above p.x: find x0 with x0 - A sin(k x0 - w t) = p.x (Newton), then y = A cos(k x0 - w t)
    float x0 = p.x;
    for (int i = 0; i < 8; i++) {
        float ph = K * x0 - w * t;
        x0 -= (x0 - A * sin(ph) - p.x) / max(1.0 - K * A * cos(ph), 0.05);
    }
    float surface = A * cos(K * x0 - w * t);
    vec3 col = p.y < surface ? vec3(0.12, 0.35, 0.5) : vec3(0.97, 0.96, 0.93);
    // the dots: a grid of water bits, each on its circle of radius A e^(k y0)
    float px = 6.0 / resolution.y;
    for (int j = 0; j < 7; j++) {
        float y0 = -0.5 * float(j);
        float r = A * exp(K * y0);
        for (int i = -1; i <= 1; i++) {
            float xs = (floor(p.x / 0.5) + float(i)) * 0.5;      // dots every 0.5 m
            float ph = K * xs - w * t;
            vec2 dot_ = vec2(xs - r * sin(ph), y0 + r * cos(ph));
            col = mix(col, j == 0 ? vec3(0.95, 0.5, 0.2) : vec3(0.9), smoothstep(2.0 * px, px, length(p - dot_) - 0.03));
            if (j == 3 && i == 0) {                                 // one circle, drawn
                vec2 center = vec2(xs, y0);
                col = mix(col, vec3(0.7, 0.8, 0.9), 0.6 * smoothstep(px, 0.0, abs(length(p - center) - r) - 0.3 * px));
            }
        }
    }
    col = mix(col, vec3(0.1), smoothstep(px, 0.0, abs(p.y - surface) - 0.5 * px) * step(0.0, surface - p.y + px));
    fragColor = vec4(col, 1.0);
}
