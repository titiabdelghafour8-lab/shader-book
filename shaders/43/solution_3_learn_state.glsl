#version 150
uniform float time;
uniform vec2 resolution;
uniform vec4 mouse;              // KodeLife: Mouse Simple, vec4, Drag + Start, in pixels
out vec4 fragColor;

// ---- A network that learns a shape: 12 neurons sigmoid(w . p + b), then sigmoid(sum of v h + c) ----
// The 49 numbers live in row 0 of the state picture: columns 0-11 the w's x, 12-23 their y, 24-35 the b's,
// 36-47 the v's, 48 c. Rows 1 and 2: Adam's running averages. Pixel (0, 3): the steps; (1, 3): the share of
// training points on the wrong side.
const int H = 12, NP = 49;
uniform sampler2D state;           // KodeLife: a Previous Render Pass parameter pointed at the state pass
float W(int i) { return texelFetch(state, ivec2(i, 0), 0).r; }
float sigmoid(float z) { return 1.0 / (1.0 + exp(-z)); }
float network(vec2 p) {
    float s = W(48);
    for (int j = 0; j < H; j++) s += W(36 + j) * sigmoid(W(j) * p.x + W(12 + j) * p.y + W(24 + j));
    return sigmoid(s);
}
// The shape to learn: a crescent, inside one circle and outside another.
float target(vec2 p) { return (length(p) < 0.38 && length(p - vec2(0.17, 0.1)) > 0.3) ? 1.0 : 0.0; }
// The 1000 training points: a 40 x 25 grid over the picture, from (-0.8, -0.5) to (0.8, 0.5).
vec2 trainingPoint(int k) { return vec2((float(k % 40) + 0.5) / 40.0 * 1.6 - 0.8, (float(k / 40) + 0.5) / 25.0 - 0.5); }
// Hard: training a network in a shader. One step of Adam every frame. Every pixel of rows 0 to 2 computes the
// gradient of its own number, through the whole network, over all 1000 training points (cross-entropy error:
// the output's error signal is simply output - target), then updates it.
float gradient(int i) {
    float g = 0.0;
    for (int k = 0; k < 1000; k++) {
        vec2 p = trainingPoint(k);
        float h[12]; float s = W(48);
        for (int j = 0; j < H; j++) { h[j] = sigmoid(W(j) * p.x + W(12 + j) * p.y + W(24 + j)); s += W(36 + j) * h[j]; }
        float d = (sigmoid(s) - target(p)) / 1000.0;                  // dE/d(the output's total)
        if (i == 48) { g += d; continue; }
        int j = i % 12;
        if (i >= 36) { g += d * h[j]; continue; }
        float dj = d * W(36 + j) * h[j] * (1.0 - h[j]);               // back through v_j and neuron j's sigmoid
        g += i < 12 ? dj * p.x : i < 24 ? dj * p.y : dj;
    }
    return g;
}
void main(void) {
    ivec2 c = ivec2(gl_FragCoord.xy);
    vec4 old = texelFetch(state, c, 0);
    if (time < 0.1 || texelFetch(state, ivec2(0, 3), 0).a == 0.0) {    // start: 12 lines through the center
        fragColor = vec4(0.0);
        float j = float(c.x % 12);
        if (c.y == 0 && c.x < 12) fragColor.r = 6.0 * cos(2.4 * j);
        if (c.y == 0 && c.x >= 12 && c.x < 24) fragColor.r = 6.0 * sin(2.4 * j);
        if (c.y == 0 && c.x >= 36 && c.x < 48) fragColor.r = mod(j, 2.0) == 0.0 ? 0.5 : -0.5;
        if (c == ivec2(0, 3)) fragColor = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }
    float n = texelFetch(state, ivec2(0, 3), 0).r + 1.0;               // this step's number
    fragColor = old;
    if (c == ivec2(0, 3)) { fragColor = vec4(n, 0.0, 0.0, 1.0); return; }
    if (c == ivec2(1, 3)) {
        float wrong = 0.0;
        for (int k = 0; k < 1000; k++) { vec2 p = trainingPoint(k); wrong += float((network(p) > 0.5) != (target(p) > 0.5)); }
        fragColor = vec4(wrong / 1000.0, 0.0, 0.0, 1.0); return;
    }
    if (c.x < NP && c.y < 3) {
        float g = gradient(c.x);
        float m = 0.9 * texelFetch(state, ivec2(c.x, 1), 0).r + 0.1 * g;
        float v = 0.99 * texelFetch(state, ivec2(c.x, 2), 0).r + 0.01 * g * g;
        if (c.y == 0) fragColor.r = W(c.x) - 0.05 * (m / (1.0 - pow(0.9, n))) / (sqrt(v / (1.0 - pow(0.99, n))) + 1e-8);
        if (c.y == 1) fragColor.r = m;
        if (c.y == 2) fragColor.r = v;
    }
}
