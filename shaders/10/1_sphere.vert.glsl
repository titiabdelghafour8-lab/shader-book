#version 150
uniform float time;
uniform vec2 resolution;
in vec4 a_position;                          // from the mesh: KodeLife hands these to every vertex
in vec3 a_normal;
in vec2 a_texcoord;
out vec3 v_normal;                           // to the fragment shader, mixed across each triangle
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
    mat4 model = rotateY(0.5 * time) * rotateX(0.4);
    mat4 view = translate(vec3(0.0, 0.0, -4.0));            // the camera steps back by 4
    mat4 proj = perspective(radians(40.0), resolution.x / resolution.y, 0.1, 100.0);
    gl_Position = proj * view * model * a_position;
    v_normal = mat3(model) * a_normal;      // a rotation turns normals like everything else
    v_uv = a_texcoord;
}
