#version 150
uniform float time;
uniform vec2 resolution;
in vec4 a_position;
in vec3 a_normal;
in vec2 a_texcoord;
out vec3 v_normal;                           // in the camera's space
out float v_depth;                           // distance in front of the camera
flat out int v_material;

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
const vec3 EYE = vec3(0.0, 4.0, 8.0);
const vec3 TARGET = vec3(0.0, 0.0, 0.0);
const float FOV = 0.6981;                    // 40 degrees
const int BALLS = 24;
vec3 ballCenter(int k) {                     // a 6 x 4 grid of balls, bobbing
    vec2 g = vec2(float(k % 6) - 2.5, float(k / 6) - 1.5);
    return vec3(1.2 * g.x, 0.45 + 0.1 * sin(2.0 * time + float(k)), 1.2 * g.y);
}

void main(void) {
    vec3 p, n;
    if (gl_InstanceID == 0) {                // the floor: a flattened ball
        p = a_position.xyz * vec3(8.0, 0.01, 8.0); n = vec3(0.0, 1.0, 0.0); v_material = 0;
    } else {
        int k = gl_InstanceID - 1;
        p = ballCenter(k) + 0.4 * a_position.xyz; n = a_normal; v_material = 1 + k % 5;
    }
    mat4 view = lookAt(EYE, TARGET);
    vec4 q = view * vec4(p, 1.0);
    v_normal = mat3(view) * n;
    v_depth = -q.z;
    gl_Position = perspective(FOV, resolution.x / resolution.y, 0.1, 50.0) * q;
}
