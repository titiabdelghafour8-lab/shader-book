#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// Smooth 3D noise: random values at the corners of a grid of unit cubes, blended smoothly between them.
float hash3(vec3 i) {
    uvec3 u = uvec3(ivec3(i) + 32768);
    uint h = u.x * 73856093u ^ u.y * 19349663u ^ u.z * 83492791u;
    h = (h ^ (h >> 13u)) * 1274126177u;
    return float(h ^ (h >> 16u)) / 4294967295.0;
}
float smoothNoise(vec3 p) {
    vec3 i = floor(p), f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
               mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float dissolveNoise(vec3 p) { return 0.65 * smoothNoise(3.0 * p) + 0.35 * smoothNoise(7.0 * p + 11.0); }

// Hard: 5_dissolve, burning from a point. Restarts every 8 seconds.
// A dissolve: every point of the object has a noise value from 0 to 1, fixed to the object; points below
// a threshold are thrown away (discard, in Godot), and a thin band just above it glows. The threshold
// rises and falls: the object burns away, then comes back. Through the holes you see the inside of the far
// side: the ray goes on to the next surface it crosses, as Godot's depth test shows the next surface once
// a nearer one is discarded (with culling off, so that the far side's inside is drawn at all).
// uses noise.part
float smin(float a, float b, float k) { float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0); return mix(b, a, h) - k * h * (1.0 - h); }
float object(vec3 p) {
    vec3 q = p - vec3(0.0, 0.9, 0.0);
    vec3 d = abs(q - vec3(0.0, -0.25, 0.0)) - vec3(0.45, 0.4, 0.45);
    float box = length(max(d, 0.0)) + min(max(d.x, max(d.y, d.z)), 0.0) - 0.08;
    return smin(box, length(q - vec3(0.0, 0.45, 0.0)) - 0.42, 0.15);
}
vec3 normalAt(vec3 p) {
    vec2 e = vec2(1e-3, 0.0);
    return normalize(vec3(object(p + e.xyy) - object(p - e.xyy), object(p + e.yxy) - object(p - e.yxy), object(p + e.yyx) - object(p - e.yyx)));
}

void main(void) {
    vec2 uv = (gl_FragCoord.xy - 0.5 * resolution) / resolution.y;
    float a = 0.4 * time;
    vec3 ro = vec3(2.8 * sin(a), 1.6, 2.8 * cos(a)), ta = vec3(0.0, 0.8, 0.0);
    vec3 fw = normalize(ta - ro), rt = normalize(cross(fw, vec3(0, 1, 0)));
    vec3 rd = normalize(fw + uv.x * rt + uv.y * cross(rt, fw));
    vec3 l = normalize(vec3(0.5, 0.9, 0.3));
    float threshold = 0.0;

    // The floor, behind everything the object doesn't cover.
    float tf = rd.y < 0.0 ? -ro.y / rd.y : 1e9;
    vec3 col = vec3(0.12, 0.13, 0.16);
    if (tf < 1e8) { vec3 pf = ro + tf * rd; col = vec3(0.25 + 0.08 * mod(floor(2.0 * pf.x) + floor(2.0 * pf.z), 2.0)) * exp(-0.05 * tf); }

    // March from surface to surface: |distance| finds the next crossing, going in or out.
    float t = 0.0;
    for (int layer = 0; layer < 4; layer++) {
        bool hit = false;
        for (int i = 0; i < 96; i++) {
            float d = abs(object(ro + t * rd));
            if (d < 1e-3) { hit = true; break; }
            t += max(d, 2e-3);
            if (t > tf || t > 20.0) break;
        }
        if (!hit) break;
        vec3 p = ro + t * rd;
        // Hard: the fire starts at one point and spreads: the threshold falls with the distance from it, so
        // what is near burns first. The noise still breaks up the front.
        vec3 ignition = vec3(0.35, 1.3, 0.3);
        float front = 0.35 * mod(time, 8.0) - length(p - ignition);   // > 0 behind the front
        float n0 = dissolveNoise(p) - front;                         // compare with 0, as threshold is now inside
        if (n0 >= threshold) {                                 // this point is still there: draw it, stop
            vec3 n = normalAt(p);
            bool front = dot(n, rd) < 0.0;
            if (!front) n = -n;
            vec3 base = front ? vec3(0.75, 0.72, 0.68) : vec3(0.3, 0.12, 0.08);   // the inside: darker, warm
            col = base * (0.25 + 0.75 * max(dot(n, l), 0.0));
            float edge = 1.0 - smoothstep(0.0, 0.06, n0 - threshold);           // just above the threshold
            col += vec3(3.0, 1.2, 0.3) * edge;                                      // the burning edge
            break;
        }
        t += 0.01;                                              // thrown away: go on to the next surface
    }
    fragColor = vec4(1.0 - exp(-col), 1.0);                     // squeeze the bright edge into 0..1
}
