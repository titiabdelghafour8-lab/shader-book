#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// a slice through a lamp, a ball and a table
void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    vec2 ball = vec2(0.15 * sin(time), 0.05);
    float seen = 0.0;
    for (int i = 0; i < 200; i++) {                // points of the lamp
        vec2 l = vec2(-0.35 + 0.7 * (float(i) + 0.5) / 200.0, 0.85);
        vec2 u = l - p;
        float t = clamp(dot(ball - p, u) / dot(u, u), 0.0, 1.0);
        seen += step(0.28, length(p + t * u - ball)) / 200.0;
    }
    vec3 lamp = seen * vec3(1.0, 0.86, 0.60) + 0.01;
    vec3 col = 0.2 * lamp;                         // dust in the air
    if (p.y < -0.70) col = lamp;                   // the table
    if (p.y < -0.76) col = vec3(0.01);
    float d = length(p - ball) - 0.28;
    col = mix(vec3(0.10, 0.20, 0.40), col, smoothstep(-px, px, d));
    if (p.y > 0.85) col = vec3(step(abs(p.x), 0.35) * step(p.y, 0.89));
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
