#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// One ray per pixel against one triangle, by Moller and Trumbore's three dot products.
// Inside the triangle, the colors are its three weights: red, green and blue for corners 0, 1, 2.
// Outside, the same weights keep going, one or two of them negative: the faint lines are where
// u, v and w = 1 - u - v cross whole tenths, and the bright ones where they cross 0.

// o + t d = p0 + u (p1 - p0) + v (p2 - p0): three equations, three unknowns t, u, v
vec3 solve(vec3 o, vec3 d, vec3 p0, vec3 p1, vec3 p2) {
    vec3 e1 = p1 - p0, e2 = p2 - p0;
    vec3 p = cross(d, e2);
    float det = dot(e1, p);                     // zero: the ray runs along the plane
    vec3 s = o - p0, q = cross(s, e1);
    return vec3(dot(e2, q), dot(s, p), dot(d, q)) / det;   // t, u, v
}

void main(void) {
    vec2 uv = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 ro = vec3(0.0, 0.0, 3.0), rd = normalize(vec3(uv, -2.0));
    // the triangle turns about the vertical axis, a little tilted
    float a = 0.6 * time, c = cos(a), s = sin(a);
    mat3 turn = mat3(c, 0.0, -s, 0.0, 1.0, 0.0, s, 0.0, c) * mat3(1.0, 0.0, 0.0, 0.0, 0.95, 0.31, 0.0, -0.31, 0.95);
    vec3 p0 = turn * vec3(-0.9, -0.6, 0.0), p1 = turn * vec3(0.9, -0.5, 0.0), p2 = turn * vec3(0.1, 0.8, 0.0);
    vec3 tuv = solve(ro, rd, p0, p1, p2);
    vec3 w = vec3(1.0 - tuv.y - tuv.z, tuv.y, tuv.z);           // the weights of corners 0, 1, 2
    vec3 col = vec3(0.06, 0.07, 0.09);
    if (tuv.x > 0.0 && abs(tuv.x) < 20.0) {
        bool inside = w.x >= 0.0 && w.y >= 0.0 && w.z >= 0.0;
        vec3 fw = fwidth(w);
        vec3 tenth = abs(fract(w * 10.0 + 0.5) - 0.5) / max(fw * 10.0, 1e-6);
        vec3 zero = abs(w) / max(fw, 1e-6);
        float faint = 1.0 - clamp(min(min(tenth.x, tenth.y), tenth.z), 0.0, 1.0);
        float bright = 1.0 - clamp(min(min(zero.x, zero.y), zero.z) - 0.5, 0.0, 1.0);
        col += 0.12 * faint * (0.4 + 0.6 * clamp(w, 0.0, 1.0)) + 0.6 * bright;
        if (inside) col = mix(vec3(0.15), w, 0.85) * (1.0 - 0.35 * faint);
    }
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
