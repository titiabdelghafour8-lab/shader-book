#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// two random numbers in [0, 1) for each cell of side 1
vec2 hash22(vec2 p) {
    highp uvec2 v = uvec2(ivec2(floor(p)));
    for (int i = 0; i < 3; i++) {
        v.x += v.y * 1664525u + 1013904223u;
        v.y += v.x * 1664525u;
        v ^= v >> 16u;
    }
    return vec2(v >> 8u) / 16777216.0;   // 24 bits, over 2^24
}
float hash21(vec2 p) { return hash22(p).x; }

// the slope at corner c, seen from the point c + v
float corner(vec2 c, vec2 v) {
    float a = 6.2831853 * hash21(c);
    return dot(vec2(cos(a), sin(a)), v);
}
// gradient noise, between -1 and 1, equal to 0 at every corner
float noise(vec2 p) {
    vec2 c = floor(p), f = p - c;
    vec2 s = f * f * (3.0 - 2.0 * f);
    vec2 X = vec2(1.0, 0.0), Y = vec2(0.0, 1.0);
    vec2 D = vec2(1.0, 1.0);
    float low  = mix(corner(c, f),         corner(c + X, f - X), s.x);
    float high = mix(corner(c + Y, f - Y), corner(c + D, f - D), s.x);
    return 1.4142135 * mix(low, high, s.y);
}

const float ZOOM = 2.1;
const float FAR = 140.0;     // beyond this, call it sky
const float TOP = 13.5;      // no summit is higher than this
const float STEP = 0.4;      // smaller is safer and slower
const int STEPS = 400, COARSE = 6;

float height(vec2 p, int octaves) {
    vec2 q = p / vec2(11.0, -11.0) + 3.0;
    float sum = 0.0, a = 0.5;
    for (int k = 0; k < octaves; k++) {
        float n = noise(q);
        if (k == 1 || k == 2) n = 0.4 - 1.4 * abs(n);       // crests
        if (k > 0) n *= clamp(0.35 + 1.6 * sum, 0.1, 1.0);  // calm
        sum += a * n;
        q = mat2(1.6, 1.2, -1.2, 1.6) * q + 7.3;
        a *= 0.5;
    }
    return 2.0 + 14.0 * sum;
}
// how high p is above the ground: this is not a distance
float map(vec3 p) { return p.y - height(p.xz, COARSE); }

float march(vec3 ro, vec3 rd) {
    float t = 0.05;
    for (int i = 0; i < STEPS; i++) {
        vec3 p = ro + t * rd;
        if (p.y > TOP && rd.y > 0.0) return FAR + 1.0;
        float gap = map(p);
        if (gap < 0.0007 * t || t > FAR) break;
        t += STEP * gap;
    }
    return t;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float a = 2.4 + 0.03 * time;              // the eye turns slowly
    vec3 ro = vec3(0.0, 9.0, 0.0);
    vec3 forward = normalize(vec3(sin(a), -0.22, -cos(a)));
    vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(right, forward);
    vec3 rd = normalize(p.x * right + p.y * up + ZOOM * forward);

    float t = march(ro, rd);
    vec3 ink = vec3(0.09, 0.13, 0.20), paper = vec3(0.95, 0.91, 0.84);
    vec3 col = mix(paper, ink, exp(-0.035 * t));
    if (t > FAR) col = paper;
    fragColor = vec4(col, 1.0);
}
