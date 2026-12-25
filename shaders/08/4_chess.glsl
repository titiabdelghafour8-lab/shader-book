#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// the integral of the square wave that is +1 on [0, 1) and -1 on [1, 2): a triangle wave
float triangle(float x) { return 1.0 - abs(mod(x, 2.0) - 1.0); }
// the mean of that square wave over [x - w/2, x + w/2]
float square(float x, float w) {
    return (triangle(x + 0.5 * w) - triangle(x - 0.5 * w)) / w;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    float px = 2.0 / resolution.y;
    // a camera at height 1, looking a little down, moving forward
    vec3 rd = normalize(vec3(p.x, p.y - 0.25, 1.6));
    vec3 ro = vec3(0.3 * sin(0.2 * time), 1.0, 2.0 * time);
    vec3 col;
    if (rd.y < 0.0) {
        float t = -ro.y / rd.y;              // where the ray meets the floor y = 0
        vec2 uv = ro.xz + t * rd.xz;
        float c;
        if (gl_FragCoord.x < 0.5 * resolution.x) {
            c = (mod(floor(uv.x) + floor(uv.y), 2.0) == 0.0) ? 1.0 : -1.0;   // left: one sample
        } else {
            vec2 w = fwidth(uv);                         // the pixel's size on the floor
            c = square(uv.x, w.x) * square(uv.y, w.y);   // right: the mean over that box
        }
        col = vec3(0.5 + 0.45 * c);          // light, between 0.05 and 0.95
    } else {
        col = vec3(0.35, 0.5, 0.8) * (1.0 - 0.6 * rd.y);
    }
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.0) col = vec3(1.0, 0.6, 0.2);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
