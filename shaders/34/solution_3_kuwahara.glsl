#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;
uniform sampler2D scene;         // KodeLife: a Previous Render Pass parameter pointed at the pass solution_3_scene

// Hard: an oil painting, by Kuwahara's filter (1976). Around each pixel, look at four square windows,
// each with the pixel in one corner. Take the window whose colors vary the least, and paint its average:
// flat areas become flat strokes, and edges stay sharp, since some window lies entirely on one side.
// Left: the toon picture. Right: painted.
const int R = 5;                 // each window is R + 1 pixels square
vec3 px(ivec2 p) { return texelFetch(scene, clamp(p, ivec2(0), ivec2(resolution) - 1), 0).rgb; }
void main(void) {
    ivec2 c = ivec2(gl_FragCoord.xy);
    vec3 col = px(c);
    if (gl_FragCoord.x > 0.5 * resolution.x) {
        float best = 1e9;
        for (int q = 0; q < 4; q++) {
            ivec2 s = ivec2(q % 2 == 0 ? -1 : 1, q < 2 ? -1 : 1);
            vec3 sum = vec3(0.0), sum2 = vec3(0.0);
            for (int j = 0; j <= R; j++) for (int i = 0; i <= R; i++) {
                vec3 v = px(c + s * ivec2(i, j));
                sum += v; sum2 += v * v;
            }
            float n = float((R + 1) * (R + 1));
            vec3 mean = sum / n, var = sum2 / n - mean * mean;
            float spread = var.r + var.g + var.b;
            if (spread < best) { best = spread; col = mean; }
        }
    }
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.0) col = vec3(0.4);
    fragColor = vec4(col, 1.0);
}
