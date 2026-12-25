#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float T = 0.5;                 // how long we listen, in seconds
const float TOP = 400.0;             // right end of the spectrum, in Hz
const int N = 512;                   // samples of the sound

float sound(float t) {               // three notes: A2, A#2 and E4
    return 0.4 * sin(6.2831853 * 110.00 * t)
         + 0.4 * sin(6.2831853 * 116.54 * t)
         + 0.2 * sin(6.2831853 * 329.63 * t);
}
float coefficient(float k, float start) {      // |c_k| on [0, T]
    vec2 c = vec2(0.0);
    for (int j = 0; j < N; j++) {
        float s = (float(j) + 0.5) / float(N);        // s = t / T
        float a = -6.2831853 * k * s;
        c += sound(start + s * T) * vec2(cos(a), sin(a));
    }
    return length(c) / float(N);
}

void main(void) {
    vec2 uv = gl_FragCoord.xy / resolution;
    float px = 2.0 / resolution.y, start = 0.02 * time;
    vec3 col = vec3(0.03, 0.04, 0.09), blue = vec3(0.45, 0.7, 1.0);
    if (uv.y > 0.5) {                          // top: the sound itself
        float y = 4.0 * uv.y - 3.0, s = sound(start + uv.x * T);
        float inside = min(y, s - y) * sign(s);
        if (s < 0.0) inside = min(-y, y - s);
        col = mix(col, blue, smoothstep(-px, px, inside));
    } else {                                   // bottom: its spectrum
        float k = floor(uv.x * TOP * T + 0.5);          // one bar per k
        float edge = abs(uv.x * TOP * T - k);
        float h = 1.9 * coefficient(k, start);
        float bar = step(edge, 0.4) * step(uv.y, h + 0.004);
        col = mix(col, vec3(1.0, 0.62, 0.25), bar);
    }
    fragColor = vec4(col, 1.0);
}
