#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float K = 40.0;       // how tight the waves are
const float SPEED = 4.0;

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;

    float r1 = length(p - vec2(-0.4, 0.0));   // distance to source 1
    float r2 = length(p - vec2( 0.4, 0.0));   // distance to source 2
    float wave = sin(K * r1 - SPEED * time) + sin(K * r2 - SPEED * time);

    vec3 crest  = vec3(1.0, 0.6, 0.2) * max( wave, 0.0);
    vec3 trough = vec3(0.1, 0.4, 1.0) * max(-wave, 0.0);
    fragColor = vec4(0.5 * (crest + trough), 1.0);
}
