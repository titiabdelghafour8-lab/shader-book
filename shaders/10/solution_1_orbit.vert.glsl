#version 150
uniform float time;
uniform vec2 resolution;
in vec4 a_position;
in vec3 a_normal;
in vec2 a_texcoord;
out vec3 v_normal;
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

// a camera at eye, looking at target: the rows of the rotation are its right, up and back axes
mat4 lookAt(vec3 eye, vec3 target, vec3 up) {
    vec3 back = normalize(eye - target);
    vec3 right = normalize(cross(up, back));
    vec3 top = cross(back, right);
    mat4 r = mat4(right.x, top.x, back.x, 0.0,
                  right.y, top.y, back.y, 0.0,
                  right.z, top.z, back.z, 0.0,
                  0.0,     0.0,   0.0,    1.0);
    return r * translate(-eye);
}

void main(void) {
    int id = gl_InstanceID;                  // 0: the big ball, 1..8: a ring of small ones
    vec3 world;
    if (id == 0) {
        world = 0.6 * a_position.xyz;
        v_part = 0;
    } else {
        float a = 6.2832 * float(id - 1) / 8.0;
        world = vec3(1.3 * cos(a), 0.0, 1.3 * sin(a)) + 0.15 * a_position.xyz;
        v_part = id == 1 ? 3 : 1;            // one red ball, to see which way we turn
    }
    float a = 0.5 * time;
    vec3 eye = vec3(4.0 * cos(a), 1.6 + 0.8 * sin(0.7 * time), 4.0 * sin(a));
    mat4 view = lookAt(eye, vec3(0.0), vec3(0.0, 1.0, 0.0));
    mat4 proj = perspective(radians(40.0), resolution.x / resolution.y, 0.1, 100.0);
    gl_Position = proj * view * vec4(world, 1.0);
    v_normal = mat3(view) * a_normal;        // each ball is only moved and scaled evenly: no inverse needed
}
