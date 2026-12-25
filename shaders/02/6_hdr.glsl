#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

vec3 encode(vec3 c) {
    c = clamp(c, 0.0, 1.0);
    return mix(12.92 * c, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

const float EXPOSURE = 1.0;                  // try 0.25 and 4.0: two stops down, two up

// a sunset, in real light: a white page in the shade is 1, the sun's disc is about 1500
vec3 scene(vec2 p) {
    vec2 sun = vec2(0.0, 0.05 + 0.03 * sin(0.2 * time));
    float horizon = -0.15;
    float h = p.y - horizon;
    vec3 sky = mix(vec3(3.0, 1.4, 0.6), vec3(0.15, 0.25, 0.7), smoothstep(0.0, 0.9, h));
    float d = length(p - sun);
    sky += vec3(6.0, 2.5, 0.8) * exp(-8.0 * d) + vec3(30.0, 12.0, 3.0) * exp(-60.0 * d);
    sky += vec3(2000.0, 1500.0, 900.0) * (1.0 - smoothstep(0.045, 0.05, d));
    if (h > 0.0) return sky;
    // the sea: a dim blue, and a column of glints under the sun
    float depth = -h;
    vec2 w = vec2(p.x, 1.0) / depth;         // where we are on the water, seen in perspective
    float wave = sin(25.0 * w.x + 3.1 * w.y + 2.0 * time) + sin(-17.0 * w.x + 4.3 * w.y + 1.3 * time)
               + sin(6.0 * w.x + 7.9 * w.y - time);
    float glint = exp(-pow((p.x - sun.x) / (0.05 + 0.4 * depth), 2.0)) * smoothstep(1.9, 2.7, wave);
    return vec3(0.04, 0.07, 0.15) + vec3(80.0, 40.0, 15.0) * glint * exp(-4.0 * depth);
}

vec3 clip(vec3 x)     { return min(x, 1.0); }
vec3 reinhard(vec3 x) { return x / (1.0 + x); }
vec3 filmic(vec3 x) {                        // Narkowicz's fit of the ACES curve (2016)
    return clamp(x * (2.51 * x + 0.03) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
}

void main(void) {
    float third = gl_FragCoord.x / resolution.x * 3.0;           // three panels, one scene
    vec2 center = vec2((floor(third) + 0.5) * resolution.x / 3.0, 0.5 * resolution.y);
    vec2 p = 2.0 * (gl_FragCoord.xy - center) / resolution.y;
    vec3 light = EXPOSURE * scene(p);
    vec3 col = third < 1.0 ? clip(light) : third < 2.0 ? reinhard(light) : filmic(light);
    float edge = abs(fract(third + 0.5) - 0.5) * resolution.x / 3.0;      // pixels to a border
    col *= smoothstep(1.0, 2.0, edge);
    fragColor = vec4(encode(col), 1.0);
}
