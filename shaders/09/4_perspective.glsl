#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float F = 1.6;                         // focal length: X = F x / z on the screen

float edge(vec2 a, vec2 b, vec2 p) {
    vec2 e = b - a, d = p - a;
    return e.x * d.y - e.y * d.x;
}

void main(void) {
    // two views side by side, each with its own center
    bool correct = gl_FragCoord.x > 0.5 * resolution.x;
    vec2 center = vec2(correct ? 0.75 : 0.25, 0.5) * resolution;
    vec2 p = 2.0 * (gl_FragCoord.xy - center) / resolution.y;

    // a square floor tile, 3 by 3, turning, seen from above at an angle
    vec3 v[4];
    vec2 uv[4] = vec2[4](vec2(0.0, 0.0), vec2(4.0, 0.0), vec2(4.0, 4.0), vec2(0.0, 4.0));
    for (int i = 0; i < 4; i++) {
        float a = 0.3 * time + 1.5707963 * float(i);
        vec2 c = 2.1213203 * vec2(cos(a), sin(a));          // the corners, around the center
        v[i] = vec3(c.x, -1.0, 4.0 + c.y);
    }
    vec3 col = vec3(0.06);
    for (int t = 0; t < 2; t++) {            // two triangles: 0, 1, 2 and 0, 2, 3
        int i0 = 0, i1 = t + 1, i2 = t + 2;
        vec2 a = F * v[i0].xy / v[i0].z, b = F * v[i1].xy / v[i1].z, c = F * v[i2].xy / v[i2].z;
        float area = edge(a, b, c);
        vec3 l = vec3(edge(b, c, p), edge(c, a, p), edge(a, b, p)) / area;   // screen weights
        if (min(l.x, min(l.y, l.z)) < 0.0) continue;
        vec2 tex;
        if (!correct) {                      // left: mix the uv with the screen weights
            tex = l.x * uv[i0] + l.y * uv[i1] + l.z * uv[i2];
        } else {                             // right: mix uv / z and 1 / z, then divide
            vec3 w = l / vec3(v[i0].z, v[i1].z, v[i2].z);
            tex = (w.x * uv[i0] + w.y * uv[i1] + w.z * uv[i2]) / (w.x + w.y + w.z);
        }
        float check = mod(floor(tex.x) + floor(tex.y), 2.0);
        col = mix(vec3(0.9, 0.85, 0.75), vec3(0.15, 0.25, 0.5), check);
    }
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.0) col = vec3(1.0, 0.6, 0.2);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
