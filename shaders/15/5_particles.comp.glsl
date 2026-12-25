#version 430
// A million particles, one per texel of a 1024 x 1024 float picture: xyz is where it is, w its age.
// They follow a flow made of swirls: the curl of a field, so the flow neither squeezes nor spreads them.
layout(local_size_x = 16, local_size_y = 16) in;
layout(rgba32f) uniform image2D particles;
uniform float time;
const float DT = 1.0 / 60.0;                 // one frame

uint hash(uint x) {                          // a well-mixed integer from an integer (a few rounds of shifts and multiplies)
    x ^= x >> 16; x *= 0x7feb352du; x ^= x >> 15; x *= 0x846ca68bu; x ^= x >> 16;
    return x;
}
float random(uint id, uint k) { return float(hash(id * 4u + k)) / 4294967295.0; }

// the field whose curl is the flow: three waves, slowly changing
vec3 potential(vec3 p) {
    float t = 0.2 * time;
    return vec3(sin(1.7 * p.y + t) + 0.5 * sin(3.1 * p.z - t),
                sin(1.9 * p.z - t) + 0.5 * sin(2.9 * p.x + t),
                sin(1.5 * p.x + t) + 0.5 * sin(3.3 * p.y - t));
}
vec3 flow(vec3 p) {                          // curl, by differences: (dPz/dy - dPy/dz, dPx/dz - dPz/dx, dPy/dx - dPx/dy)
    const float e = 0.01;
    vec3 dx = (potential(p + vec3(e, 0.0, 0.0)) - potential(p - vec3(e, 0.0, 0.0))) / (2.0 * e);
    vec3 dy = (potential(p + vec3(0.0, e, 0.0)) - potential(p - vec3(0.0, e, 0.0))) / (2.0 * e);
    vec3 dz = (potential(p + vec3(0.0, 0.0, e)) - potential(p - vec3(0.0, 0.0, e))) / (2.0 * e);
    return vec3(dy.z - dz.y, dz.x - dx.z, dx.y - dy.x);
}

void main(void) {
    ivec2 ij = ivec2(gl_GlobalInvocationID.xy);
    uint id = uint(ij.y * 1024 + ij.x);
    vec4 s = imageLoad(particles, ij);
    float life = 4.0 + 4.0 * random(id, 0u);
    if (s.w <= 0.0 || s.w > life) {          // born again: in a small ball at the center, at a random age
        vec3 d = vec3(random(id, 1u), random(id, 2u), random(id, 3u)) * 2.0 - 1.0;
        s = vec4(0.4 * d, s.w <= 0.0 ? life * random(id, 3u) + 1e-3 : 1e-3);
    } else {
        vec3 v = 0.3 * flow(s.xyz) - 2.0 * s.xyz * max(length(s.xyz) - 1.0, 0.0);   // swirl, kept in a ball
        s.xyz += v * DT;
        s.w += DT;
    }
    imageStore(particles, ij, s);
}
