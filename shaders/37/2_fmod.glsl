#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// The same rings, left with GLSL's mod, right with what HLSL's fmod computes: a remainder with the sign
// of x, which equals mod only while x is positive. Where 8r - 2t < 0, inside the circle of radius t/4
// (drawn in white), fmod returns numbers between -1 and 0, the line test takes them all for a line, and the
// inside goes dark. The circle grows with time; it restarts every 8 seconds.
float hlslFmod(float x, float y) { return x - y * trunc(x / y); }

void main(void) {
    float t = mod(time, 8.0);
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    bool right = gl_FragCoord.x > 0.5 * resolution.x;
    p.x += right ? -0.5 * resolution.x / resolution.y : 0.5 * resolution.x / resolution.y;
    float r = length(p), a = atan(p.y, p.x);
    float x = 8.0 * r - 2.0 * t;
    float rings = right ? hlslFmod(x, 1.0) : mod(x, 1.0);
    float petals = 0.5 + 0.5 * cos(6.0 * a + 4.0 * r - t);
    float band = smoothstep(0.35, 0.45, abs(rings - 0.5));
    vec3 col = mix(vec3(0.12, 0.16, 0.35), vec3(1.0, 0.62, 0.25), petals * exp(-1.2 * r));
    col *= 1.0 - 0.6 * band;
    col = mix(col, vec3(1.0), smoothstep(0.012, 0.0, abs(r - 0.25 * t)) * 0.7);   // the circle r = t/4
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.0) col = vec3(0.0);
    fragColor = vec4(col, 1.0);
}
