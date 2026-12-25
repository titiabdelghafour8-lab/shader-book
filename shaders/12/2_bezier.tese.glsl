#version 410
uniform float time;
uniform vec2 resolution;
layout(quads, equal_spacing, cw) in;
in vec3 tc_cp[];
patch in int tc_kind;
patch in int tc_a;
patch in int tc_b;
out vec3 te_pos;
out vec3 te_normal;
out vec2 te_uv;
flat out int te_kind;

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

void main(void) {
    float u = gl_TessCoord.x, v = gl_TessCoord.y;
    vec3 p, n;
    if (tc_kind == 0) {                      // the bicubic patch: sum of B_i(v) B_j(u) P_ij
        vec4 bu = bern(u), bv = bern(v), du = dbern(u), dv = dbern(v);
        vec3 pu = vec3(0.0), pv = vec3(0.0);
        p = vec3(0.0);
        for (int i = 0; i < 4; i++)
            for (int j = 0; j < 4; j++) {
                p += bv[i] * bu[j] * tc_cp[4 * i + j];
                pu += bv[i] * du[j] * tc_cp[4 * i + j];
                pv += dv[i] * bu[j] * tc_cp[4 * i + j];
            }
        n = normalize(cross(pv, pu));
    } else {                                 // a small ball, or a thin tube: around (u), along (v)
        float a = 6.2832 * u, b = 3.14159 * v;
        if (tc_kind == 1) {
            n = vec3(sin(b) * cos(a), cos(b), sin(b) * sin(a));
            p = tc_cp[tc_a] + 0.07 * n;
        } else {
            vec3 s = tc_cp[tc_a], e = tc_cp[tc_b], t = normalize(e - s);
            vec3 x = normalize(cross(t, abs(t.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))), y = cross(t, x);
            n = cos(a) * x + sin(a) * y;
            p = mix(s, e, v) + 0.015 * n;
        }
    }
    te_pos = p; te_normal = n; te_uv = vec2(u, v); te_kind = tc_kind;
    mat4 view = lookAt(vec3(4.5 * sin(0.2 * time), 3.5, 4.5 * cos(0.2 * time)), vec3(0.0, -0.2, 0.0));
    mat4 proj = perspective(radians(40.0), resolution.x / resolution.y, 0.1, 100.0);
    gl_Position = proj * view * vec4(p, 1.0);
}
