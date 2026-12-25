#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float F = 1.6;                         // focal length

float edge(vec2 a, vec2 b, vec2 p) {
    vec2 e = b - a, d = p - a;
    return e.x * d.y - e.y * d.x;
}
mat3 turn(float a, float b) {                // a turn around y, then around x
    mat3 ry = mat3(cos(a), 0.0, -sin(a),  0.0, 1.0, 0.0,  sin(a), 0.0, cos(a));
    mat3 rx = mat3(1.0, 0.0, 0.0,  0.0, cos(b), sin(b),  0.0, -sin(b), cos(b));
    return rx * ry;
}
// the six faces, each a quad of corner numbers, counterclockwise seen from outside
const ivec4 FACES[6] = ivec4[6](ivec4(0, 4, 6, 2), ivec4(1, 3, 7, 5), ivec4(0, 1, 5, 4),
                                ivec4(2, 6, 7, 3), ivec4(0, 2, 3, 1), ivec4(4, 5, 7, 6));
float triangle(float x) { return 1.0 - abs(mod(x, 2.0) - 1.0); }     // chapter 8
float square(float x, float w) { return (triangle(x + 0.5 * w) - triangle(x - 0.5 * w)) / w; }

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;

    // 1. the vertex stage: move the 8 corners, then project them
    mat3 R = turn(0.7 * time + 0.6, 0.45 * time + 0.7);
    vec3 v[8];
    for (int i = 0; i < 8; i++) {
        vec3 c = vec3((i & 1) == 0 ? -1.0 : 1.0, (i & 2) == 0 ? -1.0 : 1.0, (i & 4) == 0 ? -1.0 : 1.0);
        v[i] = R * c + vec3(0.0, 0.0, 4.5);  // in front of the camera
    }
    // 2. for each triangle: is my pixel inside, and is it nearer than what we have?
    float best = 0.0;                        // the largest 1/z so far: the depth buffer
    vec2 uv = vec2(0.0);                     // what the winner hands to the fragment stage
    vec3 n = vec3(0.0);
    float wire = 1e9;                        // the winner's distance to its nearest edge, in pixels
    for (int f = 0; f < 6; f++) {
        ivec4 q = FACES[f];
        vec3 fn = normalize(cross(v[q.y] - v[q.x], v[q.z] - v[q.x]));
        if (dot(fn, v[q.x]) >= 0.0) continue;                // it faces away: cull it
        for (int t = 0; t < 2; t++) {
            int i0 = q.x, i1 = t == 0 ? q.y : q.z, i2 = t == 0 ? q.z : q.w;
            vec2 u1 = t == 0 ? vec2(1.0, 0.0) : vec2(1.0, 1.0), u2 = t == 0 ? vec2(1.0, 1.0) : vec2(0.0, 1.0);
            vec2 a = F * v[i0].xy / v[i0].z, b = F * v[i1].xy / v[i1].z, c = F * v[i2].xy / v[i2].z;
            vec3 e = vec3(edge(b, c, p), edge(c, a, p), edge(a, b, p));
            vec3 l = e / edge(a, b, c);
            if (min(l.x, min(l.y, l.z)) < 0.0) continue;
            vec3 w = l / vec3(v[i0].z, v[i1].z, v[i2].z);    // weights of 1/z
            float invz = w.x + w.y + w.z;                    // 1/z is affine on the screen
            if (invz <= best) continue;                      // the depth test
            best = invz;
            uv = 4.0 * (w.y * u1 + w.z * u2) / invz;         // corner i0 has uv = (0, 0)
            n = fn;
            // an edge function over the edge's length is a distance on the screen
            vec3 d = abs(e) / vec3(length(c - b), length(a - c), length(b - a)) * 0.5 * resolution.y;
            wire = (t == 0) ? min(d.x, d.z) : min(d.x, d.y);    // skip the diagonal of the quad
        }
    }
    // the fragment stage, outside every branch, so that fwidth sees its neighbors
    vec2 fw = fwidth(uv);
    float check = 0.5 + 0.5 * square(uv.x, fw.x) * square(uv.y, fw.y);
    vec3 base = mix(vec3(0.85, 0.8, 0.7), vec3(0.8, 0.35, 0.15), check);
    float sun = max(dot(n, normalize(vec3(-0.5, 0.8, -0.6))), 0.0);
    vec3 col = best > 0.0 ? base * (0.15 + 0.85 * sun) : vec3(0.05, 0.06, 0.1);
    col = mix(col, vec3(0.05), (1.0 - smoothstep(0.5, 1.5, wire)) * step(0.0, best - 1e-9));
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
