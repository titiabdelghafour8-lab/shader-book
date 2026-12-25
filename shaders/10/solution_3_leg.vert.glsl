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

mat3 frame(vec3 a, float len, float r) {
    vec3 up = abs(a.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
    vec3 b = normalize(cross(a, up));
    vec3 c = cross(a, b);
    return mat3(a * len, b * r, c * r);
}
const float L1 = 0.95;                      // thigh
const float L2 = 0.85;                      // shin

// two bones from hip to foot, the knee bending toward 'bend'
vec3 knee(vec3 hip, vec3 foot, vec3 bend) {
    vec3 d = foot - hip;
    float c = min(length(d), L1 + L2 - 1e-4);          // out of reach: stretch straight
    vec3 a = normalize(d);
    float x = (L1 * L1 - L2 * L2 + c * c) / (2.0 * c);   // law of cosines, along the hip-foot line
    float y = sqrt(max(L1 * L1 - x * x, 0.0));          // and away from it
    vec3 side = normalize(bend - dot(bend, a) * a);
    return hip + x * a + y * side;
}

void main(void) {
    int id = gl_InstanceID;                  // 0 floor, 1 thigh, 2 shin, 3 hip, 4 knee, 5 where the foot should go
    vec3 hip = vec3(0.0, 1.5, 0.0);
    float u = fract(0.4 * time);
    vec3 target = u < 0.6 ? vec3(0.9 - 3.0 * u, 0.0, 0.0)                    // planted, sliding back
                          : vec3(-0.9 + 4.5 * (u - 0.6), 0.5 * sin(3.14159 * (u - 0.6) / 0.4), 0.0);
    target.x *= 1.0 + 0.4 * step(3.0, mod(time, 6.0));  // every other few seconds, step too far
    vec3 foot = target;
    vec3 k = knee(hip, foot, vec3(1.0, 0.0, 0.0));     // knees bend forward
    vec3 footReached = k + L2 * normalize(foot - k);
    vec3 center;
    mat3 M;
    v_part = 2;
    if (id == 0) { center = vec3(0.0, -0.02, 0.0); M = mat3(2.0, 0.0, 0.0, 0.0, 0.02, 0.0, 0.0, 0.0, 1.0); }
    else if (id == 1) { center = 0.5 * (hip + k); M = frame(normalize(k - hip), 0.5 * L1, 0.07); v_part = 1; }
    else if (id == 2) { center = 0.5 * (k + footReached); M = frame(normalize(footReached - k), 0.5 * L2, 0.06); v_part = 1; }
    else if (id == 3) { center = hip; M = mat3(0.1); }
    else if (id == 4) { center = k; M = mat3(0.09); }
    else { center = target; M = mat3(0.05); v_part = 3; }
    vec3 world = center + M * a_position.xyz;
    mat4 view = translate(vec3(0.0, -0.8, -4.2)) * rotateX(0.15) * rotateY(-0.5);
    mat4 proj = perspective(radians(40.0), resolution.x / resolution.y, 0.1, 100.0);
    gl_Position = proj * view * vec4(world, 1.0);
    v_normal = mat3(view) * (transpose(inverse(M)) * a_normal);
}
