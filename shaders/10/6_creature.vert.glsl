#version 150
uniform float time;
uniform vec2 resolution;
in vec4 a_position;
in vec3 a_normal;
in vec2 a_texcoord;
out vec3 v_normal;
out vec3 v_world;
out vec3 v_local;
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

const float F = 0.8;                         // steps per second, per leg
const float A = 0.14;                        // half the length of a step
const float SPEED = 4.0 * A * F;             // the ground slides back exactly as fast as a planted foot
const int SEGMENTS = 10;

// the middle of body segment k (k = 0 is the head); the creature stays near x = 0, the floor moves
vec3 bodyCenter(int k) {
    float s = float(k);
    return vec3(0.9 - 0.2 * s,
                0.42 + 0.02 * sin(6.2832 * 2.0 * F * time - 0.8 * s),
                0.1 * sin(1.7 * time - 0.55 * s));
}

float radiusOf(int k) { return k == 0 ? 0.2 : 0.17 - 0.008 * float(k); }

// where a foot is, measured from its hip, at phase u in [0, 1)
vec3 foot(float u) {
    if (u < 0.5) return vec3(A * (1.0 - 4.0 * u), 0.0, 0.0);        // planted: slides back at SPEED
    float w = 2.0 * (u - 0.5);                                         // in the air: swings forward
    return vec3(-A * cos(3.14159265 * w), 0.12 * sin(3.14159265 * w), 0.0);
}

// a matrix whose columns are the three axes of an ellipsoid; a basis around direction a
mat3 frame(vec3 a, float len, float r) {
    vec3 up = abs(a.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
    vec3 b = normalize(cross(a, up));
    vec3 c = cross(a, b);
    return mat3(a * len, b * r, c * r);
}

void main(void) {
    int id = gl_InstanceID;
    vec3 center;
    mat3 M;                                  // sphere point p goes to center + M p
    if (id == 0) {                           // the floor: a flattened sphere
        v_part = 0;
        center = vec3(0.0, -0.02, 0.0);
        M = mat3(6.0, 0.0, 0.0,  0.0, 0.02, 0.0,  0.0, 0.0, 6.0);
    } else if (id <= SEGMENTS) {             // the body
        int k = id - 1;
        v_part = 1 + k;
        center = bodyCenter(k);
        float r = radiusOf(k);
        M = mat3(r * 1.15, 0.0, 0.0,  0.0, r, 0.0,  0.0, 0.0, r);
    } else if (id <= 3 * SEGMENTS) {         // the legs: one stretched sphere from hip to foot
        int j = id - SEGMENTS - 1;
        int k = j / 2;
        float side = (j % 2 == 0) ? -1.0 : 1.0;
        v_part = 20;
        vec3 body = bodyCenter(k);
        vec3 hip = body + vec3(0.0, -0.06, 0.1 * side);
        float u = fract(F * time + 0.1 * float(k) + (side > 0.0 ? 0.5 : 0.0));
        vec3 f = vec3(0.9 - 0.2 * float(k), 0.0, 0.34 * side) + foot(u);
        vec3 d = f - hip;
        center = 0.5 * (hip + f);
        M = frame(normalize(d), 0.5 * length(d), 0.028);
    } else {                                 // the eyes
        float side = (id == 3 * SEGMENTS + 1) ? -1.0 : 1.0;
        v_part = 21;
        center = bodyCenter(0) + vec3(0.15, 0.1, 0.09 * side);
        M = mat3(0.05);
    }
    vec3 world = center + M * a_position.xyz;
    mat4 view = translate(vec3(0.05, -0.25, -3.1)) * rotateX(0.38) * rotateY(-0.75);
    mat4 proj = perspective(radians(40.0), resolution.x / resolution.y, 0.1, 100.0);
    gl_Position = proj * view * vec4(world, 1.0);
    v_normal = mat3(view) * (transpose(inverse(M)) * a_normal);
    v_world = world;
    v_local = a_position.xyz;
}
