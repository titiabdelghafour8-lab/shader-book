#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D bright;       // the first pass, 5_bright
out vec4 fragColor;

// Bloom, second pass: a wide Gaussian blur of the bright parts, across. sigma = 20 photo pixels.
void main(void) {
    float s = resolution.y / 512.0, sigma = 20.0;
    vec3 sum = vec3(0.0); float total = 0.0;
    for (int i = -60; i <= 60; i++) {
        float w = exp(-float(i * i) / (2.0 * sigma * sigma));
        ivec2 p = clamp(ivec2(gl_FragCoord.xy + vec2(s * float(i), 0.0)), ivec2(0), ivec2(resolution) - 1);
        sum += w * texelFetch(bright, p, 0).rgb;
        total += w;
    }
    fragColor = vec4(sum / total, 1.0);
}
