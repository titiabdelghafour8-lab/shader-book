#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;                 // the last picture
out vec4 fragColor;

const float KEEP = 0.98;                     // light left, each frame

vec3 palette(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.12, 0.25)));
}

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 col = KEEP * texture(prevFrame, uv).rgb;
    for (int i = 0; i < 5; i++) {            // five pens
        float a = 0.8 * time + 1.2566371 * float(i);
        vec2 pen = vec2(1.35 * cos(a),
                        0.75 * sin(2.0 * a + 0.4 * time));
        vec3 ink = palette(0.45 + 0.05 * time + 0.12 * float(i));
        float away = smoothstep(0.02, 0.05, length(p - pen));
        col = max(col, ink * (1.0 - away));
    }
    fragColor = vec4(col, 1.0);
}
