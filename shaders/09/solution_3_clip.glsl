#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float F = 1.6;
const float NEAR = 0.1;                      // nothing closer than this to the eye

float edge(vec2 a, vec2 b, vec2 p) {
    vec2 e = b - a, d = p - a;
    return e.x * d.y - e.y * d.x;
}
vec3 col;
float best;
void raster(vec2 p, vec3 A, vec3 B, vec3 C) {     // one triangle, all in front of the eye
    vec2 a = F * A.xy / A.z, b = F * B.xy / B.z, c = F * C.xy / C.z;
    float area = edge(a, b, c);
    if (abs(area) < 1e-9) return;
    vec3 l = vec3(edge(b, c, p), edge(c, a, p), edge(a, b, p)) / area;
    if (min(l.x, min(l.y, l.z)) < 0.0) return;
    vec3 w = l / vec3(A.z, B.z, C.z);
    float invz = w.x + w.y + w.z;
    if (invz <= best) return;
    best = invz;
    vec3 q = (w.x * A + w.y * B + w.z * C) / invz;           // the point, in camera space
    float check = mod(floor(q.x) + floor(q.z), 2.0);
    col = mix(vec3(0.9, 0.85, 0.75), vec3(0.15, 0.25, 0.5), check);
}

void main(void) {
    bool clip = gl_FragCoord.x > 0.5 * resolution.x;
    vec2 center = vec2(clip ? 0.75 : 0.25, 0.5) * resolution;
    vec2 p = 2.0 * (gl_FragCoord.xy - center) / resolution.y;
    col = vec3(0.06); best = 0.0;
    // one huge floor triangle; one of its corners is behind the camera
    vec3 V[3] = vec3[3](vec3(-6.0, -1.0, 8.0), vec3(6.0, -1.0, 8.0), vec3(1.5 * sin(0.4 * time), -1.0, -3.0));
    if (!clip) {
        raster(p, V[0], V[1], V[2]);         // left: project it anyway
    } else {
        // right: cut the triangle by the plane z = NEAR (Sutherland and Hodgman), keep the front
        vec3 P[4]; int n = 0;
        for (int i = 0; i < 3; i++) {
            vec3 a = V[i], b = V[(i + 1) % 3];
            if (a.z >= NEAR) { P[n] = a; n++; }
            if ((a.z >= NEAR) != (b.z >= NEAR)) {           // the edge crosses the plane
                P[n] = mix(a, b, (NEAR - a.z) / (b.z - a.z)); n++;
            }
        }
        for (int i = 1; i + 1 < n; i++) raster(p, P[0], P[i], P[i + 1]);   // a fan of triangles
    }
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.0) col = vec3(1.0, 0.6, 0.2);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
