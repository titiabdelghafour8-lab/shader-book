#version 150
uniform float time;
uniform vec2 resolution;
in vec4 a_position;
in vec3 a_normal;
in vec2 a_texcoord;
out vec3 v_normal;
out vec3 v_color;
flat out float v_glow;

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
float hash(float n) { return fract(sin(n) * 43758.5453); }

void main(void) {
    float k = float(gl_InstanceID);
    float life = fract(0.3 * time + hash(k));            // each spark is born again every 3.3 seconds
    vec3 dir = normalize(vec3(2.0 * hash(k + 1.0) - 1.0, 1.2 + hash(k + 2.0), 2.0 * hash(k + 3.0) - 1.0));
    vec3 c = dir * 4.0 * life + vec3(0.0, -4.0, 0.0) * life * life;     // thrown up, falling back
    vec3 p = c + 0.09 * (1.0 - 0.7 * life) * a_position.xyz;
    v_normal = a_normal;
    v_color = mix(vec3(1.0, 0.8, 0.3), vec3(1.0, 0.2, 0.05), life);
    v_glow = 1.0 - life;
    mat4 view = lookAt(vec3(0.0, 1.0, 4.5), vec3(0.0, 0.9, 0.0));
    gl_Position = perspective(radians(45.0), resolution.x / resolution.y, 0.1, 50.0) * view * vec4(p, 1.0);
    v_normal = mat3(view) * a_normal;
}
