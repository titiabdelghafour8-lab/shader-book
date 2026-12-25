#version 150
uniform float time;
uniform vec2 resolution;
in vec4 a_position;
in vec3 a_normal;
in vec2 a_texcoord;
out vec3 v_pos;                              // where we are, in the world
out vec2 v_uv;
out vec3 v_t;                                // the wall's frame: along u, along v, out of the wall
out vec3 v_b;
out vec3 v_n;
flat out int v_part;

mat4 perspective(float fovy, float aspect, float n, float f) {
    float k = 1.0 / tan(0.5 * fovy);
    return mat4(k / aspect, 0.0, 0.0, 0.0,
                0.0, k, 0.0, 0.0,
                0.0, 0.0, (f + n) / (n - f), -1.0,
                0.0, 0.0, 2.0 * f * n / (n - f), 0.0);
}
// a camera at eye, looking at target (see chapter 10, challenge 1)
mat4 lookAt(vec3 eye, vec3 target) {
    vec3 back = normalize(eye - target);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), back));
    vec3 top = cross(back, right);
    return mat4(right.x, top.x, back.x, 0.0,
                right.y, top.y, back.y, 0.0,
                right.z, top.z, back.z, 0.0,
                -dot(right, eye), -dot(top, eye), -dot(back, eye), 1.0);
}

void main(void) {
    v_part = gl_InstanceID;                  // 0: the wall, 1: the ground
    vec3 p;
    if (gl_InstanceID == 0) {
        float s = 3.0 * a_position.x;        // along the wall, from -3 to 3
        float y = 1.1 + 1.1 * a_position.y;  // up, from 0 to 2.2
        p = vec3(s, y, 0.5 * sin(0.9 * s));  // the wall curves in and out
        v_uv = vec2(s, y);                   // one copy of the texture per unit
        // the derivatives of p along u and v, then the normal from their cross product
        v_t = normalize(vec3(1.0, 0.0, 0.45 * cos(0.9 * s)));
        v_b = vec3(0.0, 1.0, 0.0);
        v_n = cross(v_t, v_b);
    } else {
        p = vec3(4.0 * a_position.x, 0.0, 2.0 - 4.0 * a_position.y);   // the ground, from z = -2 to 6
        v_uv = p.xz;
        v_t = vec3(1.0, 0.0, 0.0); v_b = vec3(0.0, 0.0, -1.0); v_n = vec3(0.0, 1.0, 0.0);
    }
    v_pos = p;
    mat4 view = lookAt(vec3(-1.4 + 0.3 * sin(0.2 * time), 1.5, 2.0), vec3(1.0, 0.9, 0.0));
    mat4 proj = perspective(radians(45.0), resolution.x / resolution.y, 0.05, 50.0);
    gl_Position = proj * view * vec4(p, 1.0);
}
