#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float segment(vec2 p, vec2 a, vec2 b) {
    vec2 u = b - a;
    float t = clamp(dot(p - a, u) / dot(u, u), 0.0, 1.0);
    return length(p - a - t * u);
}
float cbrt(float x) { return sign(x) * pow(abs(x), 1.0 / 3.0); }

// the parameter t in [0, 1] of the point of the curve A, B, C nearest to p
float nearest(vec2 p, vec2 A, vec2 B, vec2 C) {
    vec2 a = B - A, b = A - 2.0 * B + C, d = A - p;
    float bb = dot(b, b);
    if (bb < 1e-8) {                         // a straight piece: chapter 3
        vec2 u = C - A;
        return clamp(dot(p - A, u) / dot(u, u), 0.0, 1.0);
    }
    // (b.b) t^3 + 3 (a.b) t^2 + (2 a.a + d.b) t + d.a = 0, divided by b.b
    float k2 = 3.0 * dot(a, b) / bb;
    float k1 = (2.0 * dot(a, a) + dot(d, b)) / bb;
    float k0 = dot(d, a) / bb;
    // t = u - k2 / 3 removes the square: u^3 + P u + Q = 0
    float P = k1 - k2 * k2 / 3.0;
    float Q = 2.0 * k2 * k2 * k2 / 27.0 - k2 * k1 / 3.0 + k0;
    float h = Q * Q / 4.0 + P * P * P / 27.0;
    if (h >= 0.0) {                          // one real root: Cardano
        float s = sqrt(h);
        float u = cbrt(-0.5 * Q + s) + cbrt(-0.5 * Q - s);
        return clamp(u - k2 / 3.0, 0.0, 1.0);
    }
    // three real roots: Viete's cosines. Keep the best of them.
    float r = sqrt(-P / 3.0);
    float phi = atan(sqrt(-h), -0.5 * Q);    // the same angle as with acos, quicker to compile
    float best = 0.0, dmin = 1e9;
    for (int k = 0; k < 3; k++) {
        float t = clamp(2.0 * r * cos((phi + 6.2831853 * float(k)) / 3.0) - k2 / 3.0, 0.0, 1.0);
        vec2 q = A + 2.0 * t * a + t * t * b;
        float dq = dot(q - p, q - p);
        if (dq < dmin) { dmin = dq; best = t; }
    }
    return best;
}
vec2 bez(vec2 A, vec2 B, vec2 C, float t) { return mix(mix(A, B, t), mix(B, C, t), t); }
float bezier(vec2 p, vec2 A, vec2 B, vec2 C) { return length(p - bez(A, B, C, nearest(p, A, B, C))); }

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    vec2 A = vec2(-1.1, -0.5);
    vec2 B = vec2(1.3 * sin(0.4 * time), 1.2 * cos(0.3 * time));
    vec2 C = vec2(1.1, -0.3);

    float d = bezier(p, A, B, C);
    vec3 col = mix(vec3(0.95, 0.6, 0.25), vec3(0.15, 0.3, 0.6), smoothstep(0.0, 1.2, d));
    col *= 0.75 + 0.25 * smoothstep(0.3, 0.5, abs(fract(10.0 * d) - 0.5));      // rings every 0.1
    col = mix(col, vec3(1.0), 1.0 - smoothstep(px, 2.0 * px, d));               // the curve

    // a probe that walks around, and its shortest way to the curve
    vec2 probe = vec2(1.2 * cos(0.7 * time), 0.8 * sin(1.1 * time));
    vec2 foot = bez(A, B, C, nearest(probe, A, B, C));
    col = mix(col, vec3(0.0), 1.0 - smoothstep(0.0, px, segment(p, probe, foot) - 0.5 * px));
    col = mix(col, vec3(0.0), 1.0 - smoothstep(0.03 - px, 0.03 + px, length(p - probe)));
    col = mix(col, vec3(1.0), 1.0 - smoothstep(0.02 - px, 0.02 + px, length(p - foot)));
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
