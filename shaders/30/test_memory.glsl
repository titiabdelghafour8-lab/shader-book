#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;
out vec4 fragColor;

vec3 past(float x, float y) {                // x, y in pixels
    return texture(prevFrame, vec2(x, y) / resolution).rgb;
}

void main(void) {
    vec2 c = floor(gl_FragCoord.xy);
    if (c.y == 0.0 && c.x < 5.0) {           // write five test pixels
        vec3 v = vec3(0.0, 0.0, 1.0);
        if (c.x == 1.0) v = vec3(1.0, 0.0, 0.0);
        if (c.x == 2.0) v = vec3(0.5 / 255.0);
        if (c.x == 3.0) v = vec3(3.0, -2.0, 0.0);
        if (c.x == 4.0) v = vec3(1.0 + 1.0 / 4096.0);
        fragColor = vec4(v, 1.0);
        return;
    }
    float ok[6];                             // and read them back
    ok[0] = max(past(0.5, 0.5).b, past(0.5, resolution.y - 0.5).b);
    ok[1] = past(0.5, 0.5).b;
    ok[2] = step(abs(past(1.0, 0.5).r - 0.5), 0.1);
    ok[3] = step(abs(past(2.5, 0.5).r * 255.0 - 0.5), 0.1);
    ok[4] = step(2.5, past(3.5, 0.5).r) * step(past(3.5, 0.5).g, -1.5);
    ok[5] = step(abs(past(4.5, 0.5).r * 4096.0 - 4097.0), 0.4);

    float x = 6.0 * gl_FragCoord.x / resolution.x;
    float r = length(vec2(fract(x) - 0.5, (gl_FragCoord.y
            - 0.5 * resolution.y) * 6.0 / resolution.x));
    float yes = ok[int(min(x, 5.0))];
    float lamp = yes > 0.5 ? step(r, 0.35) : step(abs(r - 0.33), 0.02);
    vec3 ink = yes > 0.5 ? vec3(0.3, 0.9, 0.5) : vec3(0.9, 0.3, 0.2);
    fragColor = vec4(mix(vec3(0.08), ink, lamp), 1.0);
}
