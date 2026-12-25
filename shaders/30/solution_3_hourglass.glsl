#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D prevFrame;
out vec4 fragColor;

const float SIZE = 5.0;                      // pixels per grain

float glass(vec2 cell) {              // negative inside the glass
    vec2 p = (2.0 * (cell + 0.5) * SIZE - resolution) / resolution.y;
    float y = abs(p.y);
    float w = 0.03 + 0.62 * smoothstep(0.0, 0.75, y);
    return max(abs(p.x) - w, y - 0.85);
}
float before(vec2 cell) {              // -1 wall, 0 empty, or a grain
    if (glass(cell) > 0.0) return -1.0;
    return texture(prevFrame, (cell + 0.5) * SIZE / resolution).r;
}

void main(void) {
    vec2 cell = floor(gl_FragCoord.xy / SIZE);
    float was = texture(prevFrame, 0.5 / resolution).r;
    float odd = 1.0 - step(0.5, was);
    if (gl_FragCoord.x < 1.0 && gl_FragCoord.y < 1.0) {
        fragColor = vec4(vec3(odd), 1.0);    // this pixel counts frames
        return;
    }
    vec2 corner = 2.0 * floor(0.5 * (cell + odd)) - odd;
    vec2 me = cell - corner;             // my place in the 2 x 2 block
    float T = before(corner + vec2(me.x, 1.0));      // my column
    float B = before(corner + vec2(me.x, 0.0));
    float T2 = before(corner + vec2(1.0 - me.x, 1.0));   // other one
    float B2 = before(corner + vec2(1.0 - me.x, 0.0));

    float g = me.y == 1.0 ? T : B;
    if (me.y == 1.0 && T > 0.0
        && (B == 0.0 || (T2 == 0.0 && B2 == 0.0)))
        g = 0.0;                             // I leave
    if (me.y == 0.0 && B == 0.0) {
        if (T > 0.0) g = T;                  // one falls on me
        else if (T == 0.0 && T2 > 0.0 && B2 != 0.0) g = T2;  // slides
    }
    if (time < 0.1) {                        // fill the top, in layers
        float y = cell.y * SIZE / resolution.y;
        g = glass(cell) > 0.0 ? -1.0 : 0.0;
        if (g == 0.0 && y > 0.6 && y < 0.88)
            g = 0.4 + 0.12 * mod(floor(30.0 * y), 6.0);
    }
    vec3 col = vec3(g, 0.8 * g * g, 0.05 + 0.1 * g);    // red remembers
    if (g < 0.0)
        col = vec3(0.10, 0.12, 0.16) + 0.5 * step(glass(cell), 0.025);
    fragColor = vec4(col, 1.0);
}
