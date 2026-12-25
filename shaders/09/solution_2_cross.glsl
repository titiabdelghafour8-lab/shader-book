#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float F = 1.6;

float edge(vec2 a, vec2 b, vec2 p) {
    vec2 e = b - a, d = p - a;
    return e.x * d.y - e.y * d.x;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    // two triangles that go through each other, in camera space
    vec3 T[6] = vec3[6](vec3(-1.6, -0.9, 3.0), vec3(1.4, -0.7, 5.0), vec3(-0.2, 1.1, 4.0),
                        vec3(-1.4, 0.8, 5.0), vec3(1.5, 0.6, 3.0), vec3(0.4, -1.1, 4.2));
    T[2].z += 1.0 * sin(0.7 * time);
    vec3 colors[2] = vec3[2](vec3(1.0, 0.55, 0.2), vec3(0.3, 0.55, 1.0));
    float best = 0.0;
    vec3 col = vec3(0.05, 0.06, 0.1);
    for (int t = 0; t < 2; t++) {
        vec3 A = T[3 * t], B = T[3 * t + 1], C = T[3 * t + 2];
        vec2 a = F * A.xy / A.z, b = F * B.xy / B.z, c = F * C.xy / C.z;
        vec3 l = vec3(edge(b, c, p), edge(c, a, p), edge(a, b, p)) / edge(a, b, c);
        if (min(l.x, min(l.y, l.z)) < 0.0) continue;
        float invz = dot(l, 1.0 / vec3(A.z, B.z, C.z));
        if (invz <= best) continue;          // per pixel: whoever is nearest here
        best = invz;
        col = colors[t] * (0.4 + 0.6 * fract(4.0 / invz));   // stripes of depth, every 0.25
    }
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
