#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float FPS = 24.0;                      // the film camera
const float N = 8.0;                         // spokes
const float RAMP = 1.0;                      // how fast the wheel speeds up, rad/s per second

float segment(vec2 p, vec2 a, vec2 b) {
    vec2 u = b - a;
    float t = clamp(dot(p - a, u) / dot(u, u), 0.0, 1.0);
    return length(p - a - t * u);
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    float T = mod(time, 24.0);
    float film = floor(T * FPS) / FPS;       // the camera only sees these instants
    float speed = RAMP * film;               // angular speed, in rad/s
    float angle = 0.5 * RAMP * film * film;  // its integral: the true angle at that instant

    // the wheel, as the film shows it
    vec2 q = p - vec2(-0.55, 0.0);
    float a = atan(q.y, q.x) - angle;
    float spoke = abs(sin(0.5 * N * a)) * length(q);           // distance to the nearest spoke, roughly
    float r = length(q);
    float wheel = max(1.0 - smoothstep(0.03 - px, 0.03 + px, abs(r - 0.8)),
                      (1.0 - smoothstep(0.015 - px, 0.015 + px, spoke)) * step(r, 0.8));
    vec3 col = mix(vec3(0.07, 0.08, 0.12), vec3(0.9), wheel);

    // the speedometer: one bar, with marks at the speeds pi FPS / N and 2 pi FPS / N
    float x = (p.x - 0.6) / 0.9;             // 0 to 1 over the bar, for 0 to 24 rad/s
    if (x > 0.0 && x < 1.0 && abs(p.y) < 0.6) {
        float y = (p.y + 0.6) / 1.2 * 24.0;  // the bar is vertical: speed goes up
        col = vec3(0.12);
        if (y < speed && abs(x - 0.5) < 0.2) col = vec3(1.0, 0.7, 0.3);
        float mark1 = 3.14159 * FPS / N, mark2 = 2.0 * mark1;
        if (abs(y - mark1) < 0.06 || abs(y - mark2) < 0.06) col = vec3(0.4, 0.7, 1.0);
    }
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
