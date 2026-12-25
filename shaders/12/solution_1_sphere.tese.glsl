#version 410
uniform float time;
uniform vec2 resolution;
layout(triangles, fractional_odd_spacing, ccw) in;
in vec3 tc_pos[];
out vec3 te_pos;
out vec3 te_normal;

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

void main(void) {
    vec3 b = gl_TessCoord;                   // barycentric: three weights that add up to 1
    vec3 p = b.x * tc_pos[0] + b.y * tc_pos[1] + b.z * tc_pos[2];
    float k = 0.5 + 0.5 * sin(0.7 * time);  // 0: flat triangles, 1: pushed out to the sphere
    p = mix(p, normalize(p), k);
    te_pos = p; te_normal = normalize(p);
    mat4 view = lookAt(vec3(0.0, 0.6, 2.6), vec3(0.0));
    mat4 proj = perspective(radians(45.0), resolution.x / resolution.y, 0.1, 100.0);
    gl_Position = proj * view * vec4(p, 1.0);
}
