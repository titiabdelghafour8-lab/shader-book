#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float SIZE = 0.7;
const float TEETH = 12.0;                     // must be even

float gear(vec2 p, float turn, float shift) {
    float a = atan(p.y, p.x) - turn;
    float tooth = clamp(2.0 * cos(TEETH * a + shift), -1.0, 1.0);
    float d = length(p) - 0.5 * SIZE - 0.025 * tooth;
    return max(d, 0.08 - length(p)) + 0.006;  // a hole, and some play
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    vec2 cell = floor(p / SIZE + 0.5);
    vec3 col = vec3(0.10, 0.11, 0.16);

    for (int i = -1; i <= 1; i++)             // teeth cross the walls
    for (int j = -1; j <= 1; j++) {
        vec2 c = cell + vec2(i, j);
        float odd = mod(c.x + c.y, 2.0);      // the chessboard
        float turn = odd < 0.5 ? 0.3 * time : -0.3 * time;
        float d = gear(p - SIZE * c, turn, 3.1415927 * odd);
        vec3 metal = mix(vec3(1.0, 0.7, 0.3), vec3(0.5, 0.6, 0.8), odd);
        metal *= 0.65 + 0.35 * smoothstep(0.0, 0.03, -d);
        col = mix(metal, col, smoothstep(-px, px, d));
    }
    fragColor = vec4(col, 1.0);
}
