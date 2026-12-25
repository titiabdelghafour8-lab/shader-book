#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

vec3 encode(vec3 c) {
    c = clamp(c, 0.0, 1.0);
    return mix(12.92 * c, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}
const mat3 RGB_TO_LMS = mat3(0.4122, 0.2119, 0.0883,
                             0.5363, 0.6807, 0.2817,
                             0.0514, 0.1074, 0.6300);
const mat3 LMS_TO_LAB = mat3(0.2105, 1.9780, 0.0259,
                             0.7936, -2.4286, 0.7828,
                            -0.0041, 0.4506, -0.8087);
vec3 cbrt(vec3 x) { return sign(x) * pow(abs(x), vec3(1.0 / 3.0)); }
vec3 toLab(vec3 rgb) { return LMS_TO_LAB * cbrt(RGB_TO_LMS * rgb); }
vec3 fromLab(vec3 lab) {
    vec3 lms = inverse(LMS_TO_LAB) * lab;
    return inverse(RGB_TO_LMS) * (lms * lms * lms);
}
vec3 fromLCh(float L, float C, float h) { return fromLab(vec3(L, C * cos(h), C * sin(h))); }
bool fits(vec3 rgb) { return all(greaterThanEqual(rgb, vec3(-1e-4))) && all(lessThanEqual(rgb, vec3(1.0001))); }

// the palette: lightness climbs evenly, the hue turns from blue to gold through red,
// and the chroma is the one we ask for, or the most the screen can show at that L and h
vec3 palette(float x) {
    x = clamp(x, 0.0, 1.0);
    float L = mix(0.22, 0.94, x);
    float h = radians(mix(265.0, 445.0, x));
    float C = 0.15 * sin(3.14159 * mix(0.12, 0.9, x));
    if (fits(fromLCh(L, C, h))) return fromLCh(L, C, h);
    float lo = 0.0, hi = C;                  // bisection on C: in at lo, out at hi
    for (int i = 0; i < 14; i++) {
        float mid = 0.5 * (lo + hi);
        if (fits(fromLCh(L, mid, h))) lo = mid; else hi = mid;
    }
    return fromLCh(L, lo, h);
}
float hash(vec2 p) {                         // chapter 5
    p = fract(p * vec2(443.897, 441.423));
    p += dot(p, p.yx + 19.19);
    return fract((p.x + p.y) * p.x);
}

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 1.0 / resolution.y;
    vec3 col;
    if (uv.y > 0.2) {                        // chapter 1's quasicrystal, in the new palette
        float sum = 0.0;
        for (float k = 0.0; k < 7.0; k += 1.0) {
            float a = 6.2831853 * k / 7.0;
            sum += cos(30.0 * dot(p, vec2(cos(a), sin(a))) + time);
        }
        col = palette(0.5 + 0.5 * sum / 7.0 * 1.6);
    } else {                                 // the palette itself, and its lightness
        float x = uv.x;
        col = palette(x);
        float L = toLab(col).x;
        float d = abs(uv.y - (0.02 + 0.16 * L));
        col = mix(col, vec3(1.0), 1.0 - smoothstep(px, 2.5 * px, d));
        col *= smoothstep(0.0, 2.0 * px, 0.2 - uv.y);
    }
    vec3 screen = encode(col);
    screen += (hash(gl_FragCoord.xy) - 0.5) / 255.0;   // dither: chapter 19 has the proof
    fragColor = vec4(screen, 1.0);
}
