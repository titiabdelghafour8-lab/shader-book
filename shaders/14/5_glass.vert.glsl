#version 150
uniform float time;
uniform vec2 resolution;
in vec4 a_position;
in vec3 a_normal;
in vec2 a_texcoord;
out vec3 v_pos;
out vec3 v_normal;
out vec2 v_uv;
flat out int v_pane;                         // -1: the floor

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
const int PANES = 6;
// pane k stands on a circle that turns; it faces the circle's center
vec3 paneCenter(int k) {
    float a = 6.2832 * float(k) / float(PANES) + 0.3 * time;
    return vec3(1.4 * cos(a), 0.55, 1.4 * sin(a));
}
vec3 paneColor(int k) { return 0.5 + 0.5 * cos(6.2832 * (float(k) / float(PANES) + vec3(0.0, 0.33, 0.67))); }
const vec3 EYE = vec3(0.0, 2.2, 5.0);
// which pane to draw as the r-th, counting from the farthest: the pane that has exactly r panes farther than it
int paneByRank(int r) {
    for (int j = 0; j < PANES; j++) {
        float dj = distance(EYE, paneCenter(j));
        int farther = 0;
        for (int i = 0; i < PANES; i++)
            if (distance(EYE, paneCenter(i)) > dj || (distance(EYE, paneCenter(i)) == dj && i < j)) farther++;
        if (farther == r) return j;
    }
    return 0;
}
void main(void) {
    vec3 p, n;
    if (gl_InstanceID == 0) {                // the floor, drawn first: it is behind everything
        p = vec3(3.0 * a_position.x, 0.0, -3.0 * a_position.y);
        n = vec3(0.0, 1.0, 0.0);
        v_pane = -1;
    } else {
        int k = paneByRank(gl_InstanceID - 1);   // the farthest first;
        vec3 c = paneCenter(k), across = normalize(vec3(-c.z, 0.0, c.x));   // along the circle
        p = c + 0.6 * a_position.x * across + vec3(0.0, 0.5 * a_position.y, 0.0);
        n = normalize(vec3(c.x, 0.0, c.z));
        v_pane = k;
    }
    v_pos = p; v_normal = n; v_uv = a_texcoord;
    gl_Position = perspective(radians(40.0), resolution.x / resolution.y, 0.1, 50.0) * lookAt(EYE, vec3(0.0, 0.3, 0.0)) * vec4(p, 1.0);
}
