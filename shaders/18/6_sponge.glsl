#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

const float ZOOM = 1.0;
const float FAR = 60.0;
const int LEVELS = 5;
float steps;

mat2 rot(float a) {
    return mat2(cos(a), sin(a), -sin(a), cos(a));
}
float map(vec3 p) {
    float d = -1e9, size = 6.0;             // start from solid rock
    for (int k = 0; k < LEVELS; k++) {
        p = abs(p - size * floor(p / size + 0.5));
        float mid = min(max(p.x, p.y),
                    min(max(p.y, p.z), max(p.z, p.x)));
        d = max(d, size / 6.0 - mid);       // three square tunnels
        size /= 3.0;
    }
    return d;
}
float march(vec3 ro, vec3 rd) {
    float t = 0.0;
    for (steps = 0.0; steps < 150.0; steps += 1.0) {
        float d = map(ro + t * rd);
        if (d < 0.001 * t || t > FAR) break;
        t += d;
    }
    return t;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    p = rot(0.1 * time) * p;                // roll the camera
    vec3 ro = vec3(0.0, 0.0, 0.8 * time);
    vec2 look = vec2(sin(0.23 * time), 0.6 * sin(0.31 * time));
    vec3 forward = normalize(vec3(look, 1.0));
    vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(right, forward);
    vec3 rd = normalize(p.x * right + p.y * up + ZOOM * forward);

    float t = march(ro, rd);
    vec3 col = vec3(0.23, 0.76, 1.10) * exp(-0.075 * steps);
    col *= 1.0 - 0.75 * exp(-0.35 * t);     // no light near the eye
    vec3 fog = mix(vec3(1.0, 0.42, 0.10), vec3(1.0, 0.90, 0.62),
                   smoothstep(6.0, 30.0, t));
    col = mix(fog, col, exp(-0.01 * t * t));
    fragColor = vec4(col, 1.0);
}
