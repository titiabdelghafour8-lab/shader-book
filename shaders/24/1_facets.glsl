#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// A rough surface, up close: a crowd of tiny flat mirrors, tilted at random. Light comes from the upper
// left; each mirror sends it back at its own angle (orange). Below, where 600 mirrors send the light:
// a bar for every 5 degrees, from -90 (back toward the left) to +90. The roughness grows and shrinks;
// at 0, every mirror is flat, and all the light goes one way, like a perfect mirror.
float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float tilt(int i, float rough) {                 // a mirror's tilt: a bell curve of width "rough", in radians
    float g = (hash(float(i)) + hash(float(i) + 0.37) + hash(float(i) + 0.71) - 1.5) * 2.0;   // about a bell curve
    return rough * g;
}
const vec2 LIGHT = vec2(0.7071, -0.7071);        // light going down and to the right: 45 degrees
float segment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}
void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    float rough = 0.35 * (0.5 - 0.5 * cos(0.4 * time));
    vec3 col = vec3(0.97, 0.96, 0.93);
    float px = 1.0 / resolution.y;
    if (uv.y > 0.45) {                           // the surface, 24 mirrors across, and their reflections
        vec2 p = vec2((uv.x - 0.5) * resolution.x / resolution.y, uv.y - 0.6) * 10.0;
        float w = 0.4;                            // a mirror's width
        int i = int(floor(p.x / w));
        for (int k = -1; k <= 1; k++) {
            int j = i + k;
            float th = tilt(j + 1000, rough);
            vec2 c = vec2((float(j) + 0.5) * w, 0.0), t = vec2(cos(th), sin(th)) * 0.5 * w;
            vec2 n = vec2(-sin(th), cos(th));
            col = mix(col, vec3(0.25), smoothstep(30.0 * px, 10.0 * px, segment(p, c - t, c + t)));
            vec2 r = reflect(LIGHT, n);
            if (r.y > 0.0) col = mix(col, vec3(0.95, 0.5, 0.15), smoothstep(15.0 * px, 5.0 * px, segment(p, c, c + 2.5 * r)));
            col = mix(col, vec3(0.55, 0.65, 0.85), 0.6 * smoothstep(15.0 * px, 5.0 * px, segment(p, c - 2.0 * LIGHT, c)));
        }
    } else if (uv.y > 0.05 && uv.y < 0.4) {     // where the light goes: a histogram
        int bin = int(floor((uv.x) * 36.0));
        float count = 0.0;
        for (int i = 0; i < 600; i++) {
            float th = tilt(i + 1000, rough);
            vec2 r = reflect(LIGHT, vec2(-sin(th), cos(th)));
            if (r.y <= 0.0) continue;             // sent into the surface: hidden by a neighbor
            float a = atan(r.x, r.y);             // from -90 to 90 degrees, 0 = straight up
            if (int(floor((a / 3.14159265 + 0.5) * 36.0)) == bin) count += 1.0;
        }
        float h = 0.05 + count / 600.0 * 1.1;
        if (uv.y < h && abs(fract(uv.x * 36.0) - 0.5) < 0.4) col = vec3(0.95, 0.5, 0.15);
        if (abs(uv.x - 0.75) * resolution.x < 1.0) col = vec3(0.3);          // the mirror direction: +45 degrees
    }
    fragColor = vec4(col, 1.0);
}
