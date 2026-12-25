#version 150
uniform float time;
uniform vec2 resolution;
in vec4 a_position;
in vec3 a_normal;
in vec2 a_texcoord;
out vec3 v_normal;
flat out int v_row;                          // flat: the same for the whole triangle, not mixed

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

void main(void) {
    int i = gl_InstanceID;                   // 0 to 9: which copy of the mesh this is
    float col = float(i % 5), row = float(i / 5);
    // each ball: squashed, tilted, turned, then put in its place
    mat4 model = translate(vec3(1.25 * (col - 2.0), 0.7 - 1.4 * row, 0.0))
               * rotateY(0.6 * time + col) * rotateZ(0.5)
               * scale(vec3(0.5, 0.15 + 0.1 * col, 0.5));
    mat4 view = translate(vec3(0.0, 0.0, -5.5));
    mat4 proj = perspective(radians(45.0), resolution.x / resolution.y, 0.1, 100.0);
    gl_Position = proj * view * model * a_position;
    v_row = i / 5;
    if (v_row == 0) v_normal = mat3(model) * a_normal;                       // top: naive
    else            v_normal = transpose(inverse(mat3(model))) * a_normal;   // bottom: right
}
