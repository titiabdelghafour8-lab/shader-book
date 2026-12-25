#version 150
uniform float time;
uniform vec2 resolution;
uniform vec3 spectrum;
uniform sampler2D prevFrame;
out vec4 fragColor;

const float C2 = 0.40;                       // (speed x dt / step)^2

float wall(vec2 p) {                         // 1 = wall, with two holes
    float hole = abs(abs(p.y) - 0.30) - 0.07;
    return step(abs(p.x + 0.7), 0.02) * step(0.0, hole);
}
vec2 before(vec2 d) {                        // (u now, u one frame ago)
    vec2 q = clamp(gl_FragCoord.xy + d, vec2(0.5), resolution - 0.5);
    return texture(prevFrame, q / resolution).rg * 3.0 - 0.6;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float s = max(1.0, floor(resolution.y / 270.0));   // the step
    vec2 u = before(vec2(0.0));
    float sum = before(vec2(s, 0.0)).x + before(vec2(-s, 0.0)).x
              + before(vec2(0.0, s)).x + before(vec2(0.0, -s)).x;
    float next = 2.0 * u.x - u.y + C2 * (sum - 4.0 * u.x);
    if (time < 0.1) next = 0.0, u = vec2(0.0);

    float d = length(p - vec2(-1.45, 0.0));  // the source
    float push = 0.6 * spectrum.x * sin(12.0 * time);
    next = mix(next, push, 1.0 - smoothstep(0.08, 0.12, d));
    float w = wall(p);
    float beach = smoothstep(0.85, 1.0, max(abs(p.x) - 0.78, abs(p.y)));
    next *= (1.0 - w) * (1.0 - 0.1 * beach);
    vec2 keep = (0.6 + vec2(next, u.x)) / 3.0;
    float blue = 0.4 + 0.5 * next / (abs(next) + 0.07);
    fragColor = vec4(keep, blue * (1.0 - w), 1.0);
}
