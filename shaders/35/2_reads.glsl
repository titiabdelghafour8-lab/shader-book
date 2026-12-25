#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

uniform sampler2D noise_;        // KodeLife: a Previous Render Pass parameter pointed at the pass 2_noise

// Each pixel reads 32 values from the picture of random numbers and averages them: the same arithmetic
// in both halves of the cycle. Three seconds each (the bar shows which):
// 0: it reads its neighbors, a few pixels around it. Neighboring pixels read nearly the same values,
//    which the GPU's caches already hold.
// 1: it reads 32 places anywhere in the picture, chosen at random: almost every read goes to memory.
void main(void) {
    int mode = int(time / 3.0) % 2;
    ivec2 size = textureSize(noise_, 0), c = ivec2(gl_FragCoord.xy);
    float sum = 0.0;
    vec2 r = texelFetch(noise_, c, 0).xy;
    for (int i = 0; i < 32; i++) {
        ivec2 at;
        if (mode == 0) at = c + ivec2(i % 6 - 3, i / 6 - 3);
        else { r = fract(r * 13.17 + vec2(0.137, 0.731) * float(i + 1)); at = ivec2(r * vec2(size)); }
        sum += texelFetch(noise_, clamp(at, ivec2(0), size - 1), 0).x;
    }
    vec3 col = vec3(sum / 32.0);
    if (gl_FragCoord.y > resolution.y - 12.0) {
        int seg = int(2.0 * gl_FragCoord.x / resolution.x);
        col = seg == mode ? vec3(1.0, 0.8, 0.3) : vec3(0.15);
    }
    fragColor = vec4(col, 1.0);
}
