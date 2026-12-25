#version 150
uniform float time;
uniform vec2 resolution;
uniform vec4 mouse;              // KodeLife: Mouse Simple, vec4, Drag + Start, in pixels
out vec4 fragColor;

// ---- Soft blobs that learn a photo: the state picture's layout, shared by all the passes ----
// 256 blobs. Blob g lives in column g: row 0 holds (x, y, log of size 1, log of size 2), row 1 (angle, red,
// green, blue); rows 2 and 3 their gradients; rows 4, 5 and 6, 7 Adam's two running averages. Rows 8 to 71,
// columns 0 to 95: the training picture's residual (what the blobs draw minus the photo). Pixel (0, 72): the
// frame counter; pixel (1, 72): the mean squared error. The pass must be at least 256 x 73 pixels.
// Positions are in units of the picture's height, y up: the picture runs from (0, 0) to (1.5, 1).
const int G = 256, TW = 96, TH = 64, ROW_IMAGE = 8, ROW_INFO = 72;
uniform sampler2D state;           // KodeLife: a Previous Render Pass parameter pointed at the state pass
vec4 S(int x, int y) { return texelFetch(state, ivec2(x, y), 0); }

// Blob g's weight at the point p, exp(-q/2), and the pieces the gradients need: u, p - center in the blob's
// own axes, and a = (1 / size1^2, 1 / size2^2).
float blob(vec2 p, vec4 A, float angle, out vec2 u, out vec2 a) {
    vec2 d = p - A.xy;
    float c = cos(angle), s = sin(angle);
    u = vec2(c * d.x + s * d.y, -s * d.x + c * d.y);
    a = exp(-2.0 * A.zw);
    return exp(-0.5 * dot(u * u, a));
}
// What all the blobs draw at p.
vec3 blobs(vec2 p) {
    vec3 sum = vec3(0.0); vec2 u, a;
    for (int g = 0; g < G; g++) { vec4 B = S(g, 1); sum += B.yzw * blob(p, S(g, 0), B.x, u, a); }
    return sum;
}
// Medium: the blobs stay on their grid, round and the same size; only their colors learn.
// The state pass: one training step every three frames. Frame 0 of each three: draw the blobs into the
// training picture, minus the photo. Frame 1: each blob's gradient, and the error. Frame 2: Adam's step.
uniform sampler2D photo;           // KodeLife: a Texture 2D parameter with lake.jpg, or your own photo
// The photo under training pixel c: the average of its pixels there (the image's top row is texel row 0).
vec3 target(ivec2 c) {
    ivec2 size = textureSize(photo, 0);
    int bx = size.x / TW, by = size.y / TH;
    vec3 sum = vec3(0.0);
    for (int i = 0; i < bx; i++)
        for (int j = 0; j < by; j++) sum += texelFetch(photo, ivec2(c.x * bx + i, (TH - 1 - c.y) * by + j), 0).rgb;
    return sum / float(bx * by);
}
vec2 pixelPoint(ivec2 c) { return (vec2(c) + 0.5) / float(TH); }

// The gradient of the error E = (1/N) sum over pixels of |residual|^2, for blob g: row 0's four numbers
// (which = 0) or row 1's (which = 1). Chain rule, from the residual r back to each number:
//   dE/dw = (2/N) r . color,  dE/dq = -w/2 dE/dw,  then q = u1^2 a1 + u2^2 a2.
vec4 gradient(int g, int which) {
    vec4 A = S(g, 0), B = S(g, 1);
    vec4 sum = vec4(0.0); vec2 u, a;
    for (int y = 0; y < TH; y++)
        for (int x = 0; x < TW; x++) {
            ivec2 c = ivec2(x, y);
            float w = blob(pixelPoint(c), A, B.x, u, a);
            if (w < 1e-6) continue;                                  // too far to matter
            vec3 r = S(x, ROW_IMAGE + y).rgb;
            if (which == 1) {
                float dq = -0.5 * w * dot(r, B.yzw);
                sum += vec4(dq * 2.0 * u.x * u.y * (a.x - a.y), w * r);   // d/dangle, d/dcolor
            } else {
                float dq = -0.5 * w * dot(r, B.yzw);
                vec2 du = dq * 2.0 * u * a;                              // dE/du
                float c0 = cos(B.x), s0 = sin(B.x);
                vec2 dd = vec2(c0 * du.x - s0 * du.y, s0 * du.x + c0 * du.y);   // back to dE/d(p - center)
                sum += vec4(-dd, dq * -2.0 * u * u * a);                 // d/dcenter, d/dlog sizes
            }
        }
    return sum * 2.0 / float(TW * TH);
}

void main(void) {
    ivec2 c = ivec2(gl_FragCoord.xy);
    vec4 old = S(c.x, c.y);
    if (time < 0.1 || S(0, ROW_INFO).a == 0.0) {                     // start: blobs on a 16 x 16 grid, black
        fragColor = vec4(0.0);
        if (c.x < G && c.y == 0) fragColor = vec4((float(c.x % 16) + 0.5) / 16.0 * 1.5, (float(c.x / 16) + 0.5) / 16.0, log(1.5 / 16.0 * 0.7), log(0.7 / 16.0));
        if (c == ivec2(0, ROW_INFO)) fragColor = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }
    float n = S(0, ROW_INFO).x;
    int phase = int(mod(n, 3.0));
    fragColor = old;
    if (c == ivec2(0, ROW_INFO)) { fragColor = vec4(n + 1.0, 0.0, 0.0, 1.0); return; }
    if (phase == 0 && c.x < TW && c.y >= ROW_IMAGE && c.y < ROW_IMAGE + TH) {
        ivec2 t = ivec2(c.x, c.y - ROW_IMAGE);
        fragColor = vec4(blobs(pixelPoint(t)) - target(t), 0.0);
    }
    if (phase == 1 && c.x < G && (c.y == 2 || c.y == 3)) fragColor = gradient(c.x, c.y - 2);
    if (phase == 1 && c == ivec2(1, ROW_INFO)) {
        float e = 0.0;
        for (int y = 0; y < TH; y++) for (int x = 0; x < TW; x++) { vec3 r = S(x, ROW_IMAGE + y).rgb; e += dot(r, r); }
        fragColor = vec4(e / float(3 * TW * TH), 0.0, 0.0, 1.0);
    }
    if (phase == 2 && c.x < G && c.y < 8 && c.y != 2 && c.y != 3) {
        int k = c.y % 2;                                             // which half of the blob: row 0 or row 1
        vec4 grad = S(c.x, 2 + k), m = S(c.x, 4 + k), v = S(c.x, 6 + k);
        m = 0.9 * m + 0.1 * grad;                                    // Adam: running average of the gradient
        v = 0.99 * v + 0.01 * grad * grad;                           // and of its square
        float step = floor(n / 3.0) + 1.0;
        vec4 lr = k == 0 ? vec4(0.003, 0.003, 0.02, 0.02) : vec4(0.03);
        vec4 move = lr * (m / (1.0 - pow(0.9, step))) / (sqrt(v / (1.0 - pow(0.99, step))) + 1e-8);
        if (k == 0) move = vec4(0.0); else move.x = 0.0;           // only red, green, blue move
        if (c.y < 2) fragColor = S(c.x, c.y) - move;
        else if (c.y < 6) fragColor = m;
        else fragColor = v;
    }
}
