#version 150
uniform float time;
uniform vec2 resolution;
in vec4 a_position;
in vec3 a_normal;
in vec2 a_texcoord;
out vec3 v_normal;
out vec3 v_local;                            // the point on the mesh, before anything moved it
flat out int v_part;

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
void main(void) {
    int i = gl_InstanceID;                   // 0: the plate, 1: the scale, 2: the marker
    float a = 0.8 * time;                    // the angle turned so far
    vec4 q = quat(vec3(1.0, 0.4, 0.2), a);
    vec3 p = a_position.xyz, n = a_normal;
    if (i == 0) {                            // a plate: a flattened ball, turned by q
        p = rotate(q, p * vec3(1.0, 0.18, 1.0)) - vec3(0.9, 0.0, 0.0);
        n = rotate(q, n * vec3(1.0, 1.0 / 0.18, 1.0));      // the normal of a scaled ball: see the text
    } else if (i == 1) {                     // a thin pole from -1 to 1
        p = p * vec3(0.03, 1.0, 0.03) + vec3(1.5, 0.0, 0.0);
    } else {                                 // a bead on the pole at height q.w = cos(a/2)
        p = p * 0.1 + vec3(1.5, q.w, 0.0);
    }
    mat4 view = translate(vec3(0.0, 0.0, -4.5)) * rotateX(0.35);
    mat4 proj = perspective(radians(40.0), resolution.x / resolution.y, 0.1, 100.0);
    gl_Position = proj * view * vec4(p, 1.0);
    v_normal = mat3(view) * n;
    v_local = a_position.xyz;
    v_part = i;
}
