#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// The slab test, in the plane. A box is where two slabs cross: a vertical band (x between two values)
// and a horizontal one. A ray is inside the vertical band for one stretch of t (orange), inside the
// horizontal one for another (blue). It is inside the box where both stretches overlap: from the
// later of the two entries to the earlier of the two exits (white). If the stretches don't overlap,
// it misses. The rays turn slowly; the dots mark where each one enters and leaves each slab.

float seg(vec2 p, vec2 a, vec2 b) {             // distance to the segment from a to b
    vec2 pa = p - a, ba = b - a;
    return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}
void main(void) {
    float px = 2.4 / resolution.y;
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y * 1.2;
    vec2 lo = vec2(-0.35, -0.3), hi = vec2(0.45, 0.25);
    vec3 col = vec3(0.07, 0.08, 0.1);
    // the two slabs, faintly, and the box where they cross
    bool inX = p.x > lo.x && p.x < hi.x, inY = p.y > lo.y && p.y < hi.y;
    if (inX) col += vec3(0.08, 0.04, 0.0);
    if (inY) col += vec3(0.0, 0.03, 0.08);
    if (inX && inY) col += vec3(0.05);
    for (int k = 0; k < 3; k++) {
        float a = 0.25 * time + 2.1 * float(k);
        vec2 o = vec2(-1.5, -0.95 + 0.5 * float(k)) + 0.25 * vec2(sin(0.7 * a), cos(0.5 * a));
        vec2 d = normalize(vec2(cos(0.35 * sin(a) + 0.2 * float(k) - 0.1), sin(0.35 * sin(a) + 0.25 * float(k) - 0.15)));
        vec2 t1 = (lo - o) / d, t2 = (hi - o) / d;
        vec2 tn = min(t1, t2), tf = max(t1, t2);          // each slab: where the ray enters and leaves it
        float enter = max(tn.x, tn.y), leave = min(tf.x, tf.y);
        float far = 3.6;
        col = mix(col, vec3(0.3), 1.0 - smoothstep(0.0, px, seg(p, o, o + far * d) - 0.5 * px));
        col = mix(col, vec3(1.0, 0.55, 0.15), 1.0 - smoothstep(0.0, px, seg(p, o + tn.x * d, o + tf.x * d) - 1.5 * px));
        col = mix(col, vec3(0.3, 0.6, 1.0), 1.0 - smoothstep(0.0, px, seg(p, o + tn.y * d, o + tf.y * d) - 1.5 * px));
        if (enter < leave)
            col = mix(col, vec3(1.0), 1.0 - smoothstep(0.0, px, seg(p, o + enter * d, o + leave * d) - 2.5 * px));
        float dots = min(min(length(p - o - tn.x * d), length(p - o - tf.x * d)), min(length(p - o - tn.y * d), length(p - o - tf.y * d)));
        col = mix(col, vec3(1.0), 1.0 - smoothstep(0.0, px, dots - 4.0 * px));
        col = mix(col, vec3(0.9), 1.0 - smoothstep(0.0, px, length(p - o) - 5.0 * px));
    }
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
