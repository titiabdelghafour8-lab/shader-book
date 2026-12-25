#version 150
// Caustics, vertex shader. Each vertex of a fine grid is a point of the water's surface. Sunlight, from
// straight above, is bent there by the water (Snell), and goes down to the floor, 1 m below. The vertex
// is drawn where its light lands, seen from above. 16 instances tile the pool with 4 x 4 grids.
// Solution 3: three times, once per color, with a slightly different index of refraction for each.
uniform float time;
uniform vec2 resolution;
in vec4 a_position;
in vec3 a_normal;
in vec2 a_texcoord;
out vec2 before, after;              // where the light enters the water, and where it lands
flat out int channel;                // 0 red, 1 green, 2 blue

// The pool's water: a few small waves. Height above rest, in meters; the pool is 2 m wide and 1 m deep.
const int NW = 5;
const vec3 WAVE[NW] = vec3[](vec3(1.8, 0.6, 0.012), vec3(-0.8, 2.2, 0.01), vec3(3.4, -1.8, 0.005),
                             vec3(-4.6, -3.2, 0.003), vec3(0.6, 5.8, 0.002));   // waves per meter in x and z, amplitude
float waterHeight(vec2 p, float t) {
    float h = 0.0;
    for (int i = 0; i < NW; i++) {
        vec2 k = 6.2831853 * WAVE[i].xy;
        h += WAVE[i].z * sin(dot(k, p) - sqrt(9.81 * length(k)) * t);   // deep water: omega^2 = g k
    }
    return h;
}
vec2 waterSlope(vec2 p, float t) {                  // the height's gradient, (dh/dx, dh/dz)
    vec2 g = vec2(0.0);
    for (int i = 0; i < NW; i++) {
        vec2 k = 6.2831853 * WAVE[i].xy;
        g += WAVE[i].z * k * cos(dot(k, p) - sqrt(9.81 * length(k)) * t);
    }
    return g;
}

void main(void) {
    channel = gl_InstanceID / 16;
    int k = gl_InstanceID % 16;
    vec2 tile = vec2(k % 4, k / 4);
    float n = channel == 0 ? 1.30 : (channel == 1 ? 1.33 : 1.37);      // blue bends more: here, ten times more than in water
    vec2 p = (a_texcoord + tile) / 4.0 * 2.0 - 1.0;          // the pool, -1 to 1 in x and z
    vec2 s = waterSlope(p, time);
    vec3 normal = normalize(vec3(-s.x, 1.0, -s.y));
    vec3 r = refract(vec3(0.0, -1.0, 0.0), normal, 1.0 / n);
    float depth = 1.0 + waterHeight(p, time);
    vec2 floorPoint = p + r.xz * depth / -r.y;
    before = p; after = floorPoint;
    gl_Position = vec4(floorPoint, 0.0, 1.0);                // seen from above: x and z on the screen
}
