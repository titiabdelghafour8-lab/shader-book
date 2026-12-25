#version 150
uniform float time;
uniform vec2 resolution;
in vec3 v_normal;
in vec3 v_world;
in vec3 v_local;
flat in int v_part;
out vec4 fragColor;

const float F = 0.8;                         // steps per second, per leg
const float A = 0.14;                        // half the length of a step
const float SPEED = 4.0 * A * F;             // the ground slides back exactly as fast as a planted foot
const int SEGMENTS = 10;

// the middle of body segment k (k = 0 is the head); the creature stays near x = 0, the floor moves
vec3 bodyCenter(int k) {
    float s = float(k);
    return vec3(0.9 - 0.2 * s,
                0.42 + 0.02 * sin(6.2832 * 2.0 * F * time - 0.8 * s),
                0.1 * sin(1.7 * time - 0.55 * s));
}

void main(void) {
    vec3 n = normalize(v_normal);
    vec3 l = normalize(vec3(0.3, 0.8, 0.5));     // light, in camera space
    float sun = max(dot(n, l), 0.0);
    vec3 col;
    if (v_part == 0) {                           // floor: a checkerboard that slides back
        vec2 g = floor(2.0 * vec2(v_world.x + SPEED * time, v_world.z));
        float check = mod(g.x + g.y, 2.0);
        col = mix(vec3(0.55, 0.5, 0.42), vec3(0.42, 0.38, 0.32), check);
        float shade = 1.0;                       // a soft shadow under each body segment
        for (int k = 0; k < SEGMENTS; k++) {
            vec2 c = bodyCenter(k).xz + vec2(-0.05, -0.08);
            shade = min(shade, smoothstep(0.08, 0.3, length(v_world.xz - c)));
        }
        col *= 0.45 + 0.55 * shade;
        col *= 0.4 + 0.6 * sun;
        col *= exp(-0.12 * dot(v_world.xz, v_world.xz));   // fade toward the edge of the world
    } else if (v_part <= SEGMENTS) {
        float k = float(v_part - 1);
        vec3 base = mix(vec3(0.25, 0.65, 0.35), vec3(0.95, 0.7, 0.2), 0.5 + 0.5 * cos(0.9 * k));
        col = base * (0.15 + 0.85 * sun) + 0.25 * pow(max(dot(reflect(-l, n), vec3(0.0, 0.0, 1.0)), 0.0), 20.0);
    } else if (v_part == 20) {
        col = vec3(0.18, 0.14, 0.12) * (0.3 + 0.7 * sun);
    } else {                                     // eye: white, with a dark pupil where it looks forward
        float look = dot(normalize(v_local), normalize(vec3(1.0, 0.1, 0.0)));
        col = look > 0.8 ? vec3(0.02) : vec3(0.95) * (0.3 + 0.7 * sun);
    }
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
