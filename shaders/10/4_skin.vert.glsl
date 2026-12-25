#version 150
uniform float time;
uniform vec2 resolution;
in vec4 a_position;
in vec3 a_normal;
in vec2 a_texcoord;
out vec3 v_normal;
out vec2 v_uv;

// GLSL fills matrices column by column: each line below is one column
mat4 translate(vec3 t) {
    return mat4(1.0, 0.0, 0.0, 0.0,
                0.0, 1.0, 0.0, 0.0,
                0.0, 0.0, 1.0, 0.0,
                t.x, t.y, t.z, 1.0);
}
mat4 rotateY(float a) {
    float c = cos(a), s = sin(a);
    return mat4(  c, 0.0,  -s, 0.0,
                0.0, 1.0, 0.0, 0.0,
                  s, 0.0,   c, 0.0,
                0.0, 0.0, 0.0, 1.0);
}
mat4 scale(vec3 s) {
    return mat4(s.x, 0.0, 0.0, 0.0,
                0.0, s.y, 0.0, 0.0,
                0.0, 0.0, s.z, 0.0,
                0.0, 0.0, 0.0, 1.0);
}
mat4 rotateZ(float a) {
    float c = cos(a), s = sin(a);
    return mat4(  c,   s, 0.0, 0.0,
                 -s,   c, 0.0, 0.0,
                0.0, 0.0, 1.0, 0.0,
                0.0, 0.0, 0.0, 1.0);
}
mat4 rotateX(float a) {
    float c = cos(a), s = sin(a);
    return mat4(1.0, 0.0, 0.0, 0.0,
                0.0,   c,   s, 0.0,
                0.0,  -s,   c, 0.0,
                0.0, 0.0, 0.0, 1.0);
}
// the camera's lens: see the derivation in the text
mat4 perspective(float fovy, float aspect, float n, float f) {
    float k = 1.0 / tan(0.5 * fovy);
    return mat4(k / aspect, 0.0, 0.0, 0.0,
                0.0, k, 0.0, 0.0,
                0.0, 0.0, (f + n) / (n - f), -1.0,
                0.0, 0.0, 2.0 * f * n / (n - f), 0.0);
}

// a quaternion q = (x, y, z, w) = (sin(a/2) axis, cos(a/2)): a turn by a around axis
vec4 quat(vec3 axis, float a) { return vec4(sin(0.5 * a) * normalize(axis), cos(0.5 * a)); }
vec3 rotate(vec4 q, vec3 v) {                // q v q*, written out
    return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v);
}
const float TWIST = 3.14159265;              // the most the second bone turns around the tube

void main(void) {
    int method = gl_InstanceID;              // 0: blend the matrices (top), 1: blend quaternions (bottom)
    // roll the grid into a tube along x: length 3, radius 0.25
    float ang = 3.14159265 * a_position.y;
    vec3 p = vec3(1.5 * a_position.x, 0.25 * cos(ang), 0.25 * sin(ang));
    vec3 n = vec3(0.0, cos(ang), sin(ang));
    // two bones meet at x = 0. The first doesn't move; the second twists around x, and bends
    float twist = TWIST * (0.5 - 0.5 * cos(0.6 * time));
    vec4 q0 = vec4(0.0, 0.0, 0.0, 1.0);
    vec4 q1 = quat(vec3(1.0, 0.0, 0.0), twist);
    float w = smoothstep(-0.6, 0.6, p.x);    // how much the second bone owns this vertex
    vec3 skinned, sn;
    if (method == 0) {
        skinned = (1.0 - w) * p + w * rotate(q1, p);          // the mean of the two moved points
        sn = (1.0 - w) * n + w * rotate(q1, n);
    } else {
        if (dot(q0, q1) < 0.0) q1 = -q1;                      // the same turn, the short way round
        vec4 q = normalize((1.0 - w) * q0 + w * q1);          // the mean of the two turns
        skinned = rotate(q, p);
        sn = rotate(q, n);
    }
    skinned.y += method == 0 ? 0.55 : -0.55;
    mat4 view = translate(vec3(0.0, 0.0, -4.0)) * rotateY(-0.5) * rotateX(0.3);
    mat4 proj = perspective(radians(40.0), resolution.x / resolution.y, 0.1, 100.0);
    gl_Position = proj * view * vec4(skinned, 1.0);
    v_normal = mat3(view) * sn;
    v_uv = a_texcoord;
}
