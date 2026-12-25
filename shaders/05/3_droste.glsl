#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float L = 1.6;        // each copy is exp(L) = 5 times smaller
const float TWIST = 1.0;    // 0 = plain, 1 = Escher

vec2 cmul(vec2 a, vec2 b) {
    return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x);
}
vec2 clog(vec2 z) { return vec2(log(length(z)), atan(z.y, z.x)); }
vec2 cexp(vec2 z) { return exp(z.x) * vec2(cos(z.y), sin(z.y)); }

// a framed evening on the square [-1,1] x [-1,1]; e is a pixel's size
vec3 painting(vec2 q, float e) {
    float hill = q.y + 0.42 - 0.13 * sin(4.0 * q.x + 1.0);
    float dune = q.y + 0.62 + 0.10 * sin(5.0 * q.x);
    float moon = length(q - vec2(0.45, 0.55)) - 0.18;
    float edge = 0.91 - max(abs(q.x), abs(q.y));

    vec3 col = vec3(1.00, 0.45, 0.30);
    col = mix(col, vec3(0.10, 0.10, 0.40), 0.5 + 0.6 * q.y);
    col = mix(vec3(1.00, 0.93, 0.75), col, smoothstep(-e, e, moon));
    col = mix(vec3(0.30, 0.12, 0.30), col, smoothstep(-e, e, hill));
    col = mix(vec3(0.13, 0.06, 0.18), col, smoothstep(-e, e, dune));
    vec3 gold = vec3(0.95, 0.72, 0.35) * (0.6 + 0.4 * sin(75.0 * edge));
    return mix(gold, col, smoothstep(-e, e, edge));
}

void main(void) {
    vec2 z = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;

    vec2 c = vec2(1.0, -TWIST * L / 6.2831853);
    vec2 w = cexp(cmul(clog(z), c) - vec2(0.3 * time, 0.0));

    // divide by exp(L) as often as needed to land in the first copy
    float n = floor(log(max(abs(w.x), abs(w.y))) / L) + 1.0;
    vec2 q = w * exp(-n * L);

    float e = 2.0 / resolution.y * length(c) * length(q) / length(z);
    fragColor = vec4(painting(q, e), 1.0);
}
