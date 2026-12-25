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

// how many times the ray from p to the right crosses the piece A, B, C (0, 1 or 2)
int crossings(vec2 p, vec2 A, vec2 B, vec2 C) {
    vec2 a = B - A, b = A - 2.0 * B + C;
    // y(t) = p.y:  b.y t^2 + 2 a.y t + (A.y - p.y) = 0
    float ts[2]; int n = 0;
    if (abs(b.y) < 1e-6) {                   // y is linear in t
        if (abs(a.y) > 1e-9) { ts[0] = (p.y - A.y) / (2.0 * a.y); n = 1; }
    } else {
        float disc = a.y * a.y - b.y * (A.y - p.y);
        if (disc >= 0.0) {
            float s = sqrt(disc);
            ts[0] = (-a.y - s) / b.y; ts[1] = (-a.y + s) / b.y; n = 2;
        }
    }
    int count = 0;
    for (int i = 0; i < 2; i++) {
        if (i >= n) break;
        float t = ts[i];                     // [0, 1): a shared end counts once
        if (t >= 0.0 && t < 1.0 && A.x + 2.0 * t * a.x + t * t * b.x > p.x) count++;
    }
    return count;
}

// a heart, as six pieces: on-curve point, control point, on-curve point, ...
const vec2 H[12] = vec2[12](
    vec2( 0.00, -0.80), vec2(-0.55, -0.35),
    vec2(-0.80,  0.10), vec2(-1.00,  0.50),
    vec2(-0.60,  0.70), vec2(-0.20,  0.85),
    vec2( 0.00,  0.45), vec2( 0.20,  0.85),
    vec2( 0.60,  0.70), vec2( 1.00,  0.50),
    vec2( 0.80,  0.10), vec2( 0.55, -0.35));

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    p *= 1.0 + 0.06 * sin(6.0 * time) * exp(-3.0 * fract(0.5 * time));   // a beat
    float d = 1e9;
    int count = 0;
    for (int i = 0; i < 6; i++) {
        vec2 A = H[2 * i], B = H[2 * i + 1], C = H[(2 * i + 2) % 12];
        d = min(d, bezier(p, A, B, C));
        count += crossings(p, A, B, C);
    }
    float sd = (count % 2 == 1) ? -d : d;    // odd: inside, so the distance is negative

    vec3 col = sd < 0.0 ? vec3(0.9, 0.25, 0.3) : vec3(0.2, 0.3, 0.5);
    col *= 0.8 + 0.2 * smoothstep(0.3, 0.5, abs(fract(10.0 * sd) - 0.5));
    col = mix(col, vec3(1.0), 1.0 - smoothstep(px, 2.0 * px, abs(sd)));
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
