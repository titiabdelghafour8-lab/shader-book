#version 410
uniform float time;
uniform vec2 resolution;
layout(quads, fractional_odd_spacing, cw) in;
in vec3 tc_cp[];
patch in float tc_side;
out vec3 te_normal;
out vec3 te_pos;

mat4 perspective(float fovy, float aspect, float n, float f) {
    float k = 1.0 / tan(0.5 * fovy);
    return mat4(k / aspect, 0.0, 0.0, 0.0,
                0.0, k, 0.0, 0.0,
                0.0, 0.0, (f + n) / (n - f), -1.0,
                0.0, 0.0, 2.0 * f * n / (n - f), 0.0);
}
mat4 lookAt(vec3 eye, vec3 target) {
    vec3 back = normalize(eye - target);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), back));
    vec3 top = cross(back, right);
    return mat4(right.x, top.x, back.x, 0.0,
                right.y, top.y, back.y, 0.0,
                right.z, top.z, back.z, 0.0,
                -dot(right, eye), -dot(top, eye), -dot(back, eye), 1.0);
}

// the four cubic Bernstein weights at t, and their derivatives
vec4 bern(float t) { float s = 1.0 - t; return vec4(s * s * s, 3.0 * s * s * t, 3.0 * s * t * t, t * t * t); }
vec4 dbern(float t) { float s = 1.0 - t; return vec4(-3.0 * s * s, 3.0 * s * s - 6.0 * s * t, 6.0 * s * t - 3.0 * t * t, 3.0 * t * t); }

void main(void) {
    float u = gl_TessCoord.x, v = gl_TessCoord.y;     // u goes around, v along the outline or spine
    vec4 bu = bern(u), bv = bern(v);
    float vd = clamp(v, 0.001, 0.999);                 // the derivatives, a hair away from the axis
    vec4 du = dbern(u), dv = dbern(vd), bvd = bern(vd);
    vec3 p = vec3(0.0), pu = vec3(0.0), pv = vec3(0.0);
    for (int i = 0; i < 4; i++)
        for (int j = 0; j < 4; j++) {
            vec3 c = tc_cp[4 * i + j];
            p += bv[i] * bu[j] * c;
            pu += bvd[i] * du[j] * c;
            pv += dv[i] * bu[j] * c;
        }
    te_normal = normalize(cross(pv, pu));              // outward, by the way the patches were built
    vec3 world = p + vec3(2.1 * tc_side, -0.9, 0.0);
    te_pos = world;
    mat4 view = lookAt(vec3(2.5 * sin(0.3 * time), 2.8, 7.8), vec3(0.0, 0.0, 0.0));
    mat4 proj = perspective(radians(40.0), resolution.x / resolution.y, 0.1, 100.0);
    gl_Position = proj * view * vec4(world, 1.0);
}
