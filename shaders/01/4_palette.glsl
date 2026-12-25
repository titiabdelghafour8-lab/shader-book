#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.33, 0.67)));
}

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    float px = 1.0 / resolution.y;
    vec3 col = palette(uv.x + 0.1 * time);

    if (uv.y < 0.5) {      // bottom half: draw the three curves
        vec3 d = abs(2.0 * uv.y - (0.05 + 0.9 * col));
        col = 1.0 - smoothstep(4.0 * px, 8.0 * px, d);
    }
    fragColor = vec4(col, 1.0);
}
