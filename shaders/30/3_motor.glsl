#version 150
uniform float time;
uniform vec2 resolution;
uniform vec3 spectrum;
uniform sampler2D prevFrame;
out vec4 fragColor;

const float SIZE = 0.12;                     // the dots of chapter 33

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}
vec2 pack(float x) {                         // two digits in base 255
    float h = floor(255.0 * x) / 255.0;
    return vec2(h, 255.0 * (x - h));
}
float unpack(vec2 c) { return c.x + c.y / 255.0; }

void main(void) {
    vec4 note = texture(prevFrame, 0.5 / resolution);   // pixel (0, 0)
    float slow = mix(note.b, spectrum.x, 0.08);         // smoothing
    float speed = 0.1 + 3.0 * slow;                  // turns per second
    float turns = fract(unpack(note.rg) + speed / 60.0);
    if (gl_FragCoord.x < 1.0 && gl_FragCoord.y < 1.0) {
        fragColor = vec4(pack(turns), slow, 1.0);       // write it down
        return;
    }
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float r = length(p), px = 2.0 / resolution.y;
    float wave = sin(9.0 * r - 6.2831853 * turns) * exp(-0.5 * r);
    vec2 q = p + 0.05 * wave * p / (r + 0.1);
    q -= SIZE * floor(q / SIZE + 0.5);
    float disc = length(q) - 0.030 - 0.022 * wave;
    vec3 night = vec3(0.02, 0.03, 0.08);
    vec3 col = mix(palette(0.85 + 0.4 * wave), night,
                   smoothstep(-px, px, disc));
    float gap = smoothstep(-px, px, r - 0.34);          // two meters
    col = mix(night, col, gap);
    col = mix(vec3(1.0, 0.6, 0.2), col,
              smoothstep(-px, px, r - 0.3 * slow));
    float raw = abs(r - 0.3 * spectrum.x) - 0.004;
    col = mix(vec3(1.0), col, smoothstep(-px, px, raw));
    fragColor = vec4(col, 1.0);
}
