#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ZOOM = 1.9;
const float W = 0.032;                        // half width of a strap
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
float star(vec2 p, float r) {                 // eight tips, at radius r
    return line(fold(p, 8.0), EIGHTH, 0.7071068 * r);
}
void put(inout vec3 col, vec3 c, float d) {   // shadow, joint, piece
    float px = 2.0 * ZOOM / resolution.y;
    col *= 1.0 - 0.45 * exp(-max(d, 0.0) / 0.025);
    col = mix(vec3(0.04), col, smoothstep(-px, px, d - 0.008));
    col = mix(c, col, smoothstep(-px, px, d));
}

void main(void) {
    vec2 p = ZOOM * (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 white = vec3(0.95, 0.91, 0.82), honey = vec3(0.87, 0.55, 0.13);
    vec3 blue  = vec3(0.05, 0.18, 0.52), green = vec3(0.02, 0.40, 0.28);
    vec3 black = vec3(0.07, 0.06, 0.09);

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
    float a = 1.1780972 + 0.13 * sin(0.4 * time);
    float h = R * cos(a);
    float d[4] = float[4](line(q, -a, h), line(q, a, h),
                 line(q, EIGHTH - a, h), line(q, a - EIGHTH, h));

    // 3. pieces first, then straps, in an order the mirror reverses
    vec3 col = d[1] > 0.0 ? blue : n < 8.0 ? honey
             : d[2] > 0.0 ? green : d[3] > 0.0 ? honey : black;
    put(col, white, star(q, 0.80 * h));
    put(col, green, star(q, 0.52 * h));
    q -= vec2(R, 0.4142136);                  // corner of the octagon
    put(col, white, star(q, 0.24));
    put(col, honey, star(q, 0.14));
    int last = n < 8.0 ? 1 : 3;
    for (int k = 0; k <= last; k++)
        put(col, white, abs(d[side > 0.0 ? k : last - k]) - W);

    fragColor = vec4(col, 1.0);
}
