#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;
uniform sampler2D state;         // KodeLife: a Previous Render Pass parameter pointed at this same pass

// Water as 196 particles (Clavet, Beaudoin and Poulin's "double density relaxation"). Each step:
// gravity changes the velocities; every particle moves; then each particle looks at its neighbors
// closer than R and pushes them away, or pulls them in, so that its density comes back to RHO0; a
// second, "near" density pushes harder at very short range, which keeps particles from clumping.
// The velocity is then what the particle actually did: (new position - old position) / step.
// Memory: particle i in pixel (i, 0) = (x, y, vx, vy). Each of these pixels replays all particles
// (chapter 31's trick), and in one pixel the pushes are done one particle after another.
const int N = 196;
const float R = 0.05;            // the reach of a particle, meters
const float RHO0 = 1.5;          // the density at rest, in units of (1 - r / R)^2 summed over neighbors
const float K = 125.0, KNEAR = 250.0;
const int SUB = 2;
const vec2 BOX = vec2(0.7, 0.45);
const float CYCLE = 12.0;        // a new dam breaks every 12 seconds

vec2 gravity(float t) { float a = 0.25 * sin(0.8 * t); return 9.8 * vec2(sin(a), -cos(a)); }   // it sloshes

void main(void) {
    ivec2 px = ivec2(gl_FragCoord.xy);
    if (px.y != 0 || px.x >= N) { fragColor = vec4(0.0); return; }
    float t = mod(time, CYCLE);
    bool start = t < 0.1 || time < 0.1;
    vec2 x[N], v[N];
    for (int i = 0; i < N; i++) {
        vec4 s = start ? vec4(0.03 + 0.025 * vec2(i % 14, i / 14), 0.0, 0.0) : texelFetch(state, ivec2(i, 0), 0);
        x[i] = s.xy; v[i] = s.zw;
    }
    float dt = 1.0 / (60.0 * float(SUB));
    for (int k = 0; k < SUB; k++) {
        vec2 g = t < 0.5 ? vec2(0.0, -9.8) : gravity(t);
        vec2 old[N];
        for (int i = 0; i < N; i++) { v[i] += dt * g; old[i] = x[i]; x[i] += dt * v[i]; }
        for (int i = 0; i < N; i++) {
            float rho = 0.0, near = 0.0;
            for (int j = 0; j < N; j++) {
                if (j == i) continue;
                float r = length(x[j] - x[i]);
                if (r < R) { float q = 1.0 - r / R; rho += q * q; near += q * q * q; }
            }
            float P = K * (rho - RHO0), Pn = KNEAR * near;
            vec2 dx = vec2(0.0);
            for (int j = 0; j < N; j++) {
                if (j == i) continue;
                vec2 d = x[j] - x[i];
                float r = length(d);
                if (r < R && r > 1e-6) {
                    float q = 1.0 - r / R;
                    vec2 D = dt * dt * (P * q + Pn * q * q) * d / r;
                    x[j] += 0.5 * D; dx -= 0.5 * D;
                }
            }
            x[i] += dx;
        }
        for (int i = 0; i < N; i++) {
            x[i] = clamp(x[i], vec2(0.005), BOX - 0.005);       // the walls
            v[i] = (x[i] - old[i]) / dt;
        }
    }
    fragColor = vec4(x[px.x], v[px.x]);
}
