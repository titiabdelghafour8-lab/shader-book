#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ZOOM = 1.45;
const float EIGHTH = 0.7853982;               // 45 degrees

mat2 rot(float a) {
    return mat2(cos(a), sin(a), -sin(a), cos(a));
}
vec2 fold(vec2 p, float n) {
    float w = 6.2831853 / n;
    float a = mod(atan(p.y, p.x) + 0.5*w, w) - 0.5*w;
    return length(p) * vec2(cos(a), abs(sin(a)));
}
float line(vec2 p, float a, float h) {        // its normal has angle a
    return dot(p, vec2(cos(a), sin(a))) - h;
}

void main(void) {
    vec2 p = ZOOM * (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 * ZOOM / resolution.y;
    float angle = atan(p.y, p.x);

    // 1. octagons on a square grid, small squares in the gaps
    vec2 q = p - 2.0 * floor(0.5 * p + 0.5);
    float n = 8.0, R = 1.0;                   // sides, center to edge
    if (abs(q.x) + abs(q.y) > 1.4142136) {
        q = rot(EIGHTH) * (q - sign(q));
        n = 4.0; R = 0.4142136;
    }
    float side = sin(n * atan(q.y, q.x));     // + or -: mirrored or not
    q = fold(q, n);

    // 2. one strap through the middle of the edge, and its reflections
    float a = 1.1780972;
    float h = R * cos(a);
    float d[4] = float[4](line(q, -a, h), line(q, a, h),
                 line(q, EIGHTH - a, h), line(q, a - EIGHTH, h));

    float slice = smoothstep(-px, px, side * length(q) / n);
    vec3 col = mix(vec3(0.80, 0.86, 0.95), vec3(0.93, 0.96, 1.00), slice);
    if (n < 8.0) col = mix(vec3(0.95, 0.88, 0.76), vec3(1.0, 0.96, 0.88), slice);
    if (n > 4.0 && p.x < 1.0 && angle > 0.0 && angle < 0.3926991)
        col = vec3(1.0, 0.80, 0.35);
    float edge = R - q.x, strap = 9.0;
    int last = n < 8.0 ? 1 : 3;
    for (int k = 0; k <= last; k++) strap = min(strap, abs(d[k]));
    col = mix(vec3(0.35, 0.42, 0.58), col, smoothstep(0.5 * px, 2.0 * px, edge));
    col = mix(vec3(0.69, 0.28, 0.06), col, smoothstep(2.0 * px, 3.5 * px, strap));
    fragColor = vec4(col, 1.0);
}
