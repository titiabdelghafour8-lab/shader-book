#version 150
uniform float time;
uniform vec2 resolution;
out vec3 v_color;

// KodeLife: the Grid mesh, Type POINTS, Instances 25, blending Additive, depth write off. Each point of the
// grid, in each instance, is one player of the chaos game, numbered by gl_VertexID and gl_InstanceID.
uint pcg(uint v) {
    uint state = v * 747796405u + 2891336453u;
    uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return (word >> 22u) ^ word;
}
uint seed;
float dice() { seed = pcg(seed); return float(seed) / 4294967295.0; }    // a new random number in 0..1

// Barnsley's fern: four affine maps, chosen with probabilities 1%, 85%, 7%, 7%. Start anywhere in the square
// from (-5, 0) to (5, 10); after the steps (one more every second, up to 30), every point lies on the fern,
// to within the width of a pixel. Colors: which map was applied last. Restarts every 34 seconds.
vec2 apply(int k, vec2 p) {
    if (k == 0) return vec2(0.0, 0.16 * p.y);                                         // the stem
    if (k == 1) return vec2(0.85 * p.x + 0.04 * p.y, -0.04 * p.x + 0.85 * p.y + 1.6); // the whole fern, smaller, a bit turned
    if (k == 2) return vec2(0.2 * p.x - 0.26 * p.y, 0.23 * p.x + 0.22 * p.y + 1.6);   // the lowest leaf on the left
    return vec2(-0.15 * p.x + 0.28 * p.y, 0.26 * p.x + 0.24 * p.y + 0.44);           // the lowest leaf on the right
}
void main(void) {
    seed = pcg(uint(gl_VertexID) + 7919u * uint(gl_InstanceID));
    vec2 p = vec2(10.0 * dice() - 5.0, 10.0 * dice());
    int steps = min(int(mod(time, 34.0)), 30);
    int last = 1;
    for (int i = 0; i < steps; i++) {
        float r = dice();
        last = r < 0.01 ? 0 : r < 0.86 ? 1 : r < 0.93 ? 2 : 3;
        p = apply(last, p);
    }
    vec3 colors[4] = vec3[4](vec3(0.8, 0.6, 0.3), vec3(0.35, 0.9, 0.35), vec3(0.6, 1.0, 0.4), vec3(0.2, 0.75, 0.55));
    v_color = (steps == 0 ? vec3(0.6) : colors[last]) * 0.05;
    gl_Position = vec4((p.x / 5.5) * resolution.y / resolution.x, p.y / 5.3 - 0.95, 0.0, 1.0);
    gl_PointSize = 1.0;
}
