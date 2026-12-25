#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// ---- Spherical harmonics: 9 functions on the sphere (bands 0, 1, 2) ----
// the real spherical harmonics up to band 2, at a unit direction d
void shBasis(vec3 d, out float Y[9]) {
    Y[0] = 0.282095;
    Y[1] = 0.488603 * d.y; Y[2] = 0.488603 * d.z; Y[3] = 0.488603 * d.x;
    Y[4] = 1.092548 * d.x * d.y; Y[5] = 1.092548 * d.y * d.z; Y[6] = 0.315392 * (3.0 * d.z * d.z - 1.0);
    Y[7] = 1.092548 * d.x * d.z; Y[8] = 0.546274 * (d.x * d.x - d.y * d.y);
}
// irradiance at a surface facing n, from the 9 coefficients: each band is weighted by the clamped
// cosine's own band: pi, 2 pi / 3, pi / 4 (Ramamoorthi and Hanrahan)
vec3 shIrradiance(vec3 c[9], vec3 n) {
    float Y[9];
    shBasis(n, Y);
    const float A[9] = float[9](3.141593, 2.094395, 2.094395, 2.094395, 0.785398, 0.785398, 0.785398, 0.785398, 0.785398);
    vec3 e = vec3(0.0);
    for (int k = 0; k < 9; k++) e += A[k] * c[k] * Y[k];
    return max(e, vec3(0.0));
}
// N directions spread evenly over the sphere: the Fibonacci spiral
vec3 fibonacci(int i, int N) {
    float z = 1.0 - (2.0 * float(i) + 1.0) / float(N);
    float phi = 2.399963 * float(i);               // the golden angle
    float r = sqrt(max(1.0 - z * z, 0.0));
    return vec3(r * cos(phi), r * sin(phi), z);
}

// ---- An outdoor sky: blue above, a bright sun, brownish ground ----
vec3 SUN_DIR = normalize(vec3(0.5, 0.5, 0.7));
vec3 environment(vec3 d) {
    vec3 sky = mix(vec3(0.75, 0.82, 0.95), vec3(0.25, 0.45, 0.85), pow(max(d.y, 0.0), 0.5));
    vec3 ground = vec3(0.25, 0.2, 0.15) * (0.6 + 0.4 * smoothstep(-0.3, 0.0, d.y));
    vec3 c = d.y > 0.0 ? sky : ground;
    c += vec3(1.0, 0.92, 0.8) * 120.0 * smoothstep(0.996, 0.998, dot(d, SUN_DIR));   // about 9 degrees across
    return c;
}


// Second pass: two balls in the open, lit only by the sky. Left: the exact light, the sky's light
// summed over 8,192 directions for every pixel. Right: from the 9 colors of the first pass, below.
uniform sampler2D coeffs;                         // the first pass, 1_coeffs, as Previous Render Pass
vec3 exact(vec3 n) {
    const int N = 8192;
    vec3 e = vec3(0.0);
    for (int i = 0; i < N; i++) { vec3 d = fibonacci(i, N); e += environment(d) * max(dot(n, d), 0.0); }
    return e * 4.0 * 3.14159265 / float(N);
}
void main(void) {
    vec3 c[9];
    for (int k = 0; k < 9; k++) c[k] = texelFetch(coeffs, ivec2(k, 0), 0).rgb;
    vec2 q = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float a = 0.25 * time;
    vec3 ro = vec3(3.2 * sin(a), 0.4, 3.2 * cos(a));
    vec3 f = normalize(-ro), r = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u = cross(r, f);
    vec3 rd = normalize(1.6 * f + q.x * r + q.y * u);
    vec3 col = environment(rd);
    col = col / (1.0 + col);
    for (int s = 0; s < 2; s++) {
        vec3 center = 0.62 * (s == 0 ? -r : r);
        vec3 oc = ro - center;
        float b = dot(oc, rd), h = b * b - dot(oc, oc) + 0.36;
        if (h > 0.0) {
            vec3 n = normalize(oc + (-b - sqrt(h)) * rd);
            vec3 e = s == 0 ? exact(n) : shIrradiance(c, n);
            vec3 L = 0.7 / 3.14159265 * e;            // a white matte ball
            col = L / (1.0 + L);
        }
    }
    // the 9 colors, as swatches along the bottom (scaled to show)
    if (gl_FragCoord.y < 0.08 * resolution.y) {
        int k = int(gl_FragCoord.x / resolution.x * 9.0);
        vec3 v = 0.5 + 0.25 * c[k];
        col = clamp(v, 0.0, 1.0);
    }
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
