#version 150
uniform float time;
uniform vec2 resolution;
in vec4 a_position;
in vec3 a_normal;
in vec2 a_texcoord;
out vec3 v_normal;
out vec2 v_uv;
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

// the flag: the grid, pushed along z by waves that start at the pole and grow away from it
vec3 flag(vec2 g) {                          // g in [-1, 1]^2
    float x = 0.5 * (g.x + 1.0);             // 0 at the pole, 1 at the free end
    float z = 0.25 * x * sin(6.0 * x - 4.0 * time + 1.5 * g.y) + 0.05 * x * sin(13.0 * x - 7.0 * time);
    return vec3(1.6 * x, 0.55 * g.y + 0.1 * x * x, z);
}

void main(void) {
    vec3 p, n;
    v_part = gl_InstanceID;
    if (gl_InstanceID == 0) {
        vec2 g = a_position.xy;
        p = flag(g);
        // the normal: the cross product of the two directions of the surface
        float e = 0.01;
        vec3 dx = flag(g + vec2(e, 0.0)) - flag(g - vec2(e, 0.0));
        vec3 dy = flag(g + vec2(0.0, e)) - flag(g - vec2(0.0, e));
        n = normalize(cross(dx, dy));
    } else {                                 // the pole: the same grid, rolled into a thin tube
        float ang = 3.14159265 * a_position.y;
        p = vec3(0.03 * cos(ang), 1.5 * a_position.x - 0.9, 0.03 * sin(ang));
        n = vec3(cos(ang), 0.0, sin(ang));
    }
    mat4 view = translate(vec3(-0.7, 0.0, -3.6)) * rotateY(-0.35) * rotateX(0.15);
    mat4 proj = perspective(radians(40.0), resolution.x / resolution.y, 0.1, 100.0);
    gl_Position = proj * view * vec4(p, 1.0);
    v_normal = mat3(view) * n;
    v_uv = a_texcoord;
}
