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


// Warm-up: the sky as the 9 colors see it. Top: the sky. Bottom: the radiance rebuilt from the 9
// colors, sum of c_k Y_k(d), in the same directions. The sun becomes a broad glow, and some
// directions even come out negative (shown in purple): 9 colors can't hold a small bright thing.
uniform sampler2D coeffs;                         // the pass 1_coeffs, as Previous Render Pass
void main(void) {
    vec3 c[9];
    for (int k = 0; k < 9; k++) c[k] = texelFetch(coeffs, ivec2(k, 0), 0).rgb;
    vec2 uv = gl_FragCoord.xy / resolution;
    bool top = uv.y > 0.5;
    // the whole sphere of directions, flattened: longitude across, latitude up
    float lon = (uv.x * 2.0 - 1.0) * 3.14159265 + 0.3 * time, lat = ((top ? uv.y - 0.5 : uv.y) * 2.0 - 0.5) * 3.14159265;
    vec3 d = vec3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon));
    vec3 col;
    if (top) col = environment(d);
    else {
        float Y[9];
        shBasis(d, Y);
        col = vec3(0.0);
        for (int k = 0; k < 9; k++) col += c[k] * Y[k];
        if (min(col.r, min(col.g, col.b)) < 0.0) col = vec3(0.5, 0.0, 0.6);
    }
    col = col / (1.0 + col);
    if (abs(uv.y - 0.5) * resolution.y < 1.0) col = vec3(1.0);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
