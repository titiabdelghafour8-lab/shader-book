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

// Warm-up: Sierpinski's carpet by the chaos game: eight maps, each shrinking the square to a third and
// moving it to one of the eight outer squares of a 3 by 3 grid (all but the middle).
void main(void) {
    seed = pcg(uint(gl_VertexID) + 7919u * uint(gl_InstanceID));
    vec2 p = 2.0 * vec2(dice(), dice()) - 1.0;
    int last = 0;
    for (int i = 0; i < 14; i++) {
        last = min(int(8.0 * dice()), 7);
        int k = last < 4 ? last : last + 1;                    // skip square 4, the middle
        vec2 cell = vec2(float(k % 3) - 1.0, float(k / 3) - 1.0);
        p = p / 3.0 + cell * (2.0 / 3.0);
    }
    v_color = vec3(0.4 + 0.08 * float(last), 0.6, 1.0 - 0.08 * float(last)) * 0.05;
    gl_Position = vec4(p.x * resolution.y / resolution.x * 0.95, p.y * 0.95, 0.0, 1.0);
    gl_PointSize = 1.0;
}
