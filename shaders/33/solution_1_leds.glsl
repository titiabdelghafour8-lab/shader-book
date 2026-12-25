#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D spectrumTex;
out vec4 fragColor;

const vec2 CELLS = vec2(20.0, 14.0);         // columns, lamps

float level(float x, float w) {              // mean over a column
    float sum = 0.0;
    for (int k = 0; k < 16; k++) {
        float at = x + w * ((float(k) + 0.5) / 16.0 - 0.5);
        sum += texture(spectrumTex, vec2(at, 0.5)).r;
    }
    return sum / 16.0;
}

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    vec2 cell = floor(uv * CELLS);
    vec2 q = abs(fract(uv * CELLS) - 0.5);

    float loud = 1.3 * level((cell.x + 0.5) / CELLS.x, 1.0 / CELLS.x);
    float height = (cell.y + 0.5) / CELLS.y;         // of this lamp
    float on = max(step(height, loud), step(cell.y, 0.0));

    vec3 ink = height < 0.6 ? vec3(0.15, 0.95, 0.40)
             : height < 0.8 ? vec3(1.00, 0.80, 0.15)
                            : vec3(1.00, 0.20, 0.15);
    float lamp = step(q.x, 0.42) * step(q.y, 0.34);
    vec3 col = ink * mix(0.10, 1.0 - 0.8 * dot(q, q), on);
    fragColor = vec4(mix(vec3(0.03), col, lamp), 1.0);
}
