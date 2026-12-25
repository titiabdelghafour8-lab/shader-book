#version 150
uniform float time;
uniform vec2 resolution;
in vec4 a_position;
in vec3 a_normal;
in vec2 a_texcoord;
out vec3 v_normal;
out vec3 v_dir;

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

// the height of the ground above the sphere, in direction d (|d| = 1): waves in many directions
float height(vec3 d) {
    mat3 turn = mat3(0.00, 0.80, 0.60,  -0.80, 0.36, -0.48,  -0.60, -0.48, 0.64);  // a fixed rotation
    float h = 0.0, amp = 0.05, freq = 3.0;
    for (int i = 0; i < 6; i++) {
        d = turn * d;
        h += amp * sin(freq * d.x + 1.7 * float(i)) * sin(freq * d.y + 0.3) * sin(freq * d.z + 2.1);
        freq *= 2.0;
        amp *= 0.5;
    }
    return max(h * 3.0 - 0.01, -0.01);       // seas are flat
}
vec3 surface(vec3 d) { return (1.0 + height(d)) * d; }

void main(void) {
    vec3 d = normalize(a_position.xyz);
    vec3 p = surface(d);
    // two directions along the sphere at d, then step a little each way
    vec3 t1 = normalize(cross(d, abs(d.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
    vec3 t2 = cross(d, t1);
    float e = 0.003;
    vec3 du = surface(normalize(d + e * t1)) - surface(normalize(d - e * t1));
    vec3 dv = surface(normalize(d + e * t2)) - surface(normalize(d - e * t2));
    vec3 n = normalize(cross(du, dv));
    if (dot(n, d) < 0.0) n = -n;
    mat4 model = rotateY(0.3 * time) * rotateX(0.4);
    mat4 view = translate(vec3(0.0, 0.0, -3.6));
    mat4 proj = perspective(radians(40.0), resolution.x / resolution.y, 0.1, 100.0);
    gl_Position = proj * view * model * vec4(p, 1.0);
    v_normal = mat3(view * model) * n;
    v_dir = d;
}
