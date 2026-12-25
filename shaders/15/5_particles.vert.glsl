#version 410
uniform float time;
uniform vec2 resolution;
uniform sampler2D particles;                 // the compute pass's picture, read as a texture
in vec4 a_position;
out vec3 v_color;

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
    int id = gl_InstanceID;                  // one instance per particle; the shape's own corners all land on it
    vec4 s = texelFetch(particles, ivec2(id % 1024, id / 1024), 0);
    float a = 0.1 * time;
    mat4 view = lookAt(vec3(2.6 * sin(a), 0.9, 2.6 * cos(a)), vec3(0.0));
    gl_Position = perspective(radians(45.0), resolution.x / resolution.y, 0.1, 50.0) * view * vec4(s.xyz, 1.0);
    float young = exp(-s.w);                 // bright when born, then cooling
    v_color = mix(vec3(0.2, 0.35, 0.9), vec3(1.0, 0.8, 0.4), young) * (0.3 + 0.7 * smoothstep(0.0, 0.3, s.w));
}
