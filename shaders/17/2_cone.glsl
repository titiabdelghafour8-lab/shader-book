#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// A cluster of 8 small faces on a curved bump, seen from an eye that circles around it. Thick: a face
// that faces the eye. Thin: one that faces away. The cluster's normals all lie within a cone of half
// angle ALPHA around its axis. When the background turns pink, the one-dot-product test has rejected the
// whole cluster: every face faces away.
const float ALPHA = 0.42;            // the bump's arc: normals from -0.42 to 0.42 radians around the axis
const vec2 AXIS = vec2(0.0, 1.0);

vec2 facePoint(float s) { return vec2(1.6 * sin(s), 1.6 * cos(s) - 1.6); }   // on a circle of radius 1.6
float segment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y * 2.2;
    float px = 4.4 / resolution.y;
    float ang = 0.5 * time;
    vec2 eye = 1.9 * vec2(sin(ang), cos(ang));
    // the cluster's bounding circle and the test
    vec2 c = vec2(0.0, -0.07); float r = 0.66;
    vec2 D = c - eye;
    float cosT = dot(AXIS, D) / length(D);                       // the one dot product
    float sinT = sqrt(max(1.0 - cosT * cosT, 0.0));
    bool rejected = length(D) * (cosT * cos(ALPHA) - sinT * sin(ALPHA)) > r;   // |D| cos(theta + alpha) > r
    vec3 col = rejected ? vec3(0.98, 0.86, 0.84) : vec3(0.97, 0.96, 0.93);
    col = mix(col, vec3(0.75), smoothstep(px, 0.0, abs(length(p - c) - r) - 0.5 * px) * 0.6);
    for (int k = 0; k < 8; k++) {
        float s0 = -ALPHA + 2.0 * ALPHA * float(k) / 8.0, s1 = s0 + 2.0 * ALPHA / 8.0;
        vec2 a = facePoint(s0), b = facePoint(s1), m = facePoint(0.5 * (s0 + s1));
        vec2 n = normalize(vec2(sin(0.5 * (s0 + s1)), cos(0.5 * (s0 + s1))));
        bool front = dot(n, eye - m) > 0.0;
        float w = front ? 3.0 * px : 1.0 * px;
        col = mix(col, front ? vec3(0.2, 0.35, 0.65) : vec3(0.45), smoothstep(px, 0.0, segment(p, a, b) - w));
        col = mix(col, vec3(0.6), smoothstep(px, 0.0, segment(p, m, m + 0.25 * n) - 0.5 * px));
    }
    col = mix(col, vec3(0.85, 0.25, 0.2), smoothstep(px, 0.0, length(p - eye) - 0.08));
    col = mix(col, vec3(0.85, 0.25, 0.2), 0.5 * smoothstep(px, 0.0, segment(p, eye, c) - 0.3 * px));
    fragColor = vec4(col, 1.0);
}
