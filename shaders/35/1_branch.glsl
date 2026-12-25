#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;


// The same expensive function, behind six kinds of branch, three seconds each (the bar at the top shows
// which). Each one runs the function for the pixels shown in color; gray pixels skip it.
// 0: every pixel.  1: none, with if.  2: none, with mix and step.  3: half, left against right.
// 4: half, in blocks of 8 by 8 pixels.  5: half, chosen pixel by pixel at random.
// Run it in a window that shows the time per frame, and compare the six.
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec3 expensive(vec2 p) {         // 200 waves, each depending on the last: a pattern that can't be shortened
    float s = 0.0;
    for (int i = 0; i < 200; i++) s += sin(p.x * float(i) * 0.3 + s) * cos(p.y * 3.0 + float(i) * s * 0.1);
    return 0.5 + 0.5 * vec3(sin(s), sin(s + 2.0), sin(s + 4.0));
}
void main(void) {
    int mode = int(time / 3.0) % 6;
    vec2 p = gl_FragCoord.xy / resolution.y;
    vec3 col = vec3(0.3);
    bool take = mode == 0 || (mode == 3 && gl_FragCoord.x < 0.5 * resolution.x)
             || (mode == 4 && hash(floor(gl_FragCoord.xy / 8.0)) < 0.5) || (mode == 5 && hash(gl_FragCoord.xy) < 0.5);
    if (mode == 1) { if (p.x > 100.0) col = expensive(p); }               // never true: skipped
    else if (mode == 2) col = mix(col, expensive(p), step(100.0, p.x));   // never true, but computed
    else if (take) col = expensive(p);
    // the bar: six segments, the current one lit
    if (gl_FragCoord.y > resolution.y - 12.0) {
        int seg = int(6.0 * gl_FragCoord.x / resolution.x);
        col = seg == mode ? vec3(1.0, 0.8, 0.3) : vec3(0.15);
        if (fract(6.0 * gl_FragCoord.x / resolution.x) * resolution.x / 6.0 < 2.0) col = vec3(0.0);
    }
    fragColor = vec4(col, 1.0);
}
