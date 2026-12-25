#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;
out vec4 fragColor;

const float KEEP = 0.99, ZOOM = 1.02, TURN = 0.012;

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}
mat2 rot(float a) {
    return mat2(cos(a), sin(a), -sin(a), cos(a));
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec2 q = rot(TURN) * p / ZOOM;           // where to read
    vec2 uv = 0.5 + 0.5 * q * resolution.y / resolution;
    vec3 col = KEEP * texture(prevFrame, uv).rgb;

    float a = atan(p.y, p.x) - 0.4 * time;   // the only thing we draw
    float d = abs(length(p) - 0.10 - 0.05 * cos(5.0 * a)) - 0.004;
    vec3 ink = palette(0.8 * time + 0.08 * cos(5.0 * a));
    col = mix(ink, col, smoothstep(0.0, 0.012, d));
    fragColor = vec4(col, 1.0);
}
