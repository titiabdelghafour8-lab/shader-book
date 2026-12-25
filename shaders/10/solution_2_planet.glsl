#version 150
uniform float time;
uniform vec2 resolution;
in vec3 v_normal;
in vec3 v_dir;
out vec4 fragColor;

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
void main(void) {
    vec3 n = normalize(v_normal);
    float h = height(normalize(v_dir));      // again, for every pixel: the coast is sharp even on big triangles
    float sun = max(dot(n, normalize(vec3(0.6, 0.5, 0.6))), 0.0);
    vec3 base = h < 0.0 ? vec3(0.08, 0.25, 0.6)
              : mix(vec3(0.3, 0.55, 0.2), vec3(0.55, 0.45, 0.35), smoothstep(0.01, 0.09, h));
    if (h > 0.12) base = vec3(0.95);
    vec3 col = base * (0.05 + 0.95 * sun);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
