#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;
uniform sampler2D state;         // KodeLife: a Previous Render Pass parameter pointed at the pass solution_1_fog_state

// The smoke, lit from the upper left: its density makes a soft relief, and the relief catches the light.
float density(vec2 c) { return texelFetch(state, clamp(ivec2(c), ivec2(0), ivec2(resolution) - 1), 0).z; }
void main(void) {
    vec2 c = gl_FragCoord.xy;
    float d = density(c);
    vec2 g = vec2(density(c + vec2(2.0, 0.0)) - density(c - vec2(2.0, 0.0)), density(c + vec2(0.0, 2.0)) - density(c - vec2(0.0, 2.0)));
    vec3 n = normalize(vec3(-2.0 * g, 1.0));
    float light = 0.65 + 0.35 * dot(n, normalize(vec3(-0.5, 0.6, 0.6)));
    float a = 1.0 - exp(-1.5 * d);
    vec2 q = c / resolution;
    vec3 back = mix(vec3(0.03, 0.035, 0.05), vec3(0.08, 0.09, 0.12), q.y);
    vec3 col = mix(back, vec3(0.8, 0.88, 0.95) * light, a);
    // the source of cold
    vec2 cp = vec2(0.5 * resolution.x, 0.93 * resolution.y);
    col = mix(col, vec3(0.5, 0.8, 1.0), smoothstep(0.02 * resolution.y, 0.0, length(c - cp)) * 0.8);
    fragColor = vec4(pow(col, vec3(1.0 / 1.2)), 1.0);
}
