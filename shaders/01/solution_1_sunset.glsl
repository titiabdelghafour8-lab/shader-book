#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    float horizon = -0.25;

    // sky: orange at the horizon, violet at the top
    float up = clamp((p.y - horizon) / 1.25, 0.0, 1.0);
    vec3 sky = mix(vec3(1.0, 0.5, 0.2), vec3(0.2, 0.1, 0.4), up);
    float d = length(p - vec2(0.0, -0.05));
    float sun = 1.0 - smoothstep(0.4 - px, 0.4 + px, d);
    vec3 col = mix(sky, vec3(1.0, 0.9, 0.6), sun);

    // sea: dark, with a wobbling column of light that gets wider towards us
    float depth = horizon - p.y;
    float wobble = 0.06 * sin(60.0 * depth / (0.2 + depth) + 2.0 * time);
    float glow = 1.0 - smoothstep(0.0, 0.35 + 0.4 * depth, abs(p.x + wobble));
    vec3 sea = mix(vec3(0.1, 0.06, 0.2), vec3(1.0, 0.6, 0.3), 0.8 * glow);

    col = mix(col, sea, smoothstep(-px, px, depth));
    fragColor = vec4(col, 1.0);
}
