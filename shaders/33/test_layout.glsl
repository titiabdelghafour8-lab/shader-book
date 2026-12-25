#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D spectrumTex;
out vec4 fragColor;

float bit(float x, int n) {                  // 12 bits, big ones first
    int k = 11 - int(x * 12.0);
    return float((n >> k) & 1);
}

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    vec3 col = vec3(0.05);
    ivec2 size = textureSize(spectrumTex, 0);
    if (uv.y > 0.9) {                        // the size, in binary
        float left = step(uv.x, 0.5), x = fract(2.0 * uv.x);
        float on = bit(x, left > 0.5 ? size.x : size.y);
        float gap = step(0.08, fract(12.0 * x)) * step(0.92, uv.y);
        vec3 ink = left > 0.5 ? vec3(1.0, 0.7, 0.2)
                              : vec3(0.3, 0.8, 1.0);
        col = ink * gap * mix(0.15, 1.0, on);
    } else if (uv.y > 0.6) {                 // the whole texture, raw
        vec2 at = vec2(uv.x, (uv.y - 0.6) / 0.3);
        col = texelFetch(spectrumTex, ivec2(at * vec2(size)), 0).rgb;
    } else {                               // its middle row, as curves
        float y = uv.y / 0.6 * 1.2 - 0.1;    // from -0.1 to 1.1
        vec3 v = texture(spectrumTex, vec2(uv.x, 0.5)).rgb;
        col += 0.8 * step(vec3(y), v) * step(0.0, y);    // r, g, b
        float px = 2.0 / resolution.y;
        if (min(abs(y), abs(y - 1.0)) < 1.5 * px) col = vec3(0.6);
    }
    fragColor = vec4(col, 1.0);
}
