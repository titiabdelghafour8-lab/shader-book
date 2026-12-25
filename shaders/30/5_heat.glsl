#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;
out vec4 fragColor;

const float D = 0.20;                        // how fast heat spreads

float before(vec2 d) {                       // red = temperature
    return texture(prevFrame, (gl_FragCoord.xy + d) / resolution).r;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float u = before(vec2(0.0));
    float sum = before(vec2(1.0, 0.0)) + before(vec2(-1.0, 0.0))
              + before(vec2(0.0, 1.0)) + before(vec2(0.0, -1.0));
    u += D * (sum - 4.0 * u);

    if (time < 0.1) {                        // rings, finer and finer
        vec2 a = abs(p);
        vec2 b = 0.7071068 * abs(vec2(p.x + p.y, p.x - p.y));
        float s = min(max(a.x, a.y), max(b.x, b.y));
        u = 0.5 + 0.5 * cos(60.0 * s * s);
    }
    float glow = pow(max(u, 0.0), 8.0);
    fragColor = vec4(u, u * u * u, 0.15 + 0.5 * glow, 1.0);
}
