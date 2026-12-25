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

// The chaos game with three corners: start anywhere, then again and again move halfway toward a corner
// chosen by the dice. Steps grow with time: 0 steps (the starting points, scattered over the square), then
// one more each second, up to 12. Restarts every 16 seconds.
void main(void) {
    seed = pcg(uint(gl_VertexID) + 7919u * uint(gl_InstanceID));
    vec2 corners[3] = vec2[3](vec2(-1.0, -0.9), vec2(1.0, -0.9), vec2(0.0, 0.83));
    vec2 p = 2.0 * vec2(dice(), dice()) - 1.0;                 // anywhere in the square
    int steps = min(int(mod(time, 16.0)), 12);
    int last = 0;
    for (int i = 0; i < steps; i++) {
        last = min(int(3.0 * dice()), 2);
        p = 0.5 * (p + corners[last]);                          // halfway to the corner
    }
    vec3 colors[3] = vec3[3](vec3(1.0, 0.35, 0.2), vec3(0.3, 0.8, 0.3), vec3(0.3, 0.5, 1.0));
    v_color = (steps == 0 ? vec3(0.6) : colors[last]) * 0.05;
    gl_Position = vec4(p.x * resolution.y / resolution.x * 1.05, p.y * 1.05, 0.0, 1.0);
    gl_PointSize = 1.0;
}
