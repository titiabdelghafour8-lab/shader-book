#version 410
uniform float time;
uniform vec2 resolution;
layout(quads, equal_spacing, cw) in;
in vec3 tc_cp[];
patch in float tc_spline;
out vec3 te_pos;
out vec3 te_normal;
out vec2 te_uv;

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

vec4 bern(float t) { float s = 1.0 - t; return vec4(s * s * s, 3.0 * s * s * t, 3.0 * s * t * t, t * t * t); }
vec4 dbern(float t) { float s = 1.0 - t; return vec4(-3.0 * s * s, 3.0 * s * s - 6.0 * s * t, 6.0 * s * t - 3.0 * t * t, 3.0 * t * t); }
// the uniform cubic B-spline weights, and their derivatives
vec4 bspl(float t) {
    float s = 1.0 - t;
    return vec4(s * s * s, 3.0 * t * t * t - 6.0 * t * t + 4.0, -3.0 * t * t * t + 3.0 * t * t + 3.0 * t + 1.0, t * t * t) / 6.0;
}
vec4 dbspl(float t) {
    float s = 1.0 - t;
    return vec4(-3.0 * s * s, 9.0 * t * t - 12.0 * t, -9.0 * t * t + 6.0 * t + 3.0, 3.0 * t * t) / 6.0;
}

void main(void) {
    float u = gl_TessCoord.x, v = gl_TessCoord.y;
    bool spline = tc_spline > 0.5;
    vec4 bu = spline ? bspl(u) : bern(u), bv = spline ? bspl(v) : bern(v);
    vec4 du = spline ? dbspl(u) : dbern(u), dv = spline ? dbspl(v) : dbern(v);
    vec3 p = vec3(0.0), pu = vec3(0.0), pv = vec3(0.0);
    for (int i = 0; i < 4; i++)
        for (int j = 0; j < 4; j++) {
            p += bv[i] * bu[j] * tc_cp[4 * i + j];
            pu += bv[i] * du[j] * tc_cp[4 * i + j];
            pv += dv[i] * bu[j] * tc_cp[4 * i + j];
        }
    te_normal = normalize(cross(pv, pu));
    p.x += spline ? 3.4 : -3.4;
    te_pos = p; te_uv = gl_TessCoord.xy;
    mat4 view = lookAt(vec3(0.0, 6.5, 8.0), vec3(0.0, -0.3, 0.0));
    mat4 proj = perspective(radians(45.0), resolution.x / resolution.y, 0.1, 100.0);
    gl_Position = proj * view * vec4(p, 1.0);
}
