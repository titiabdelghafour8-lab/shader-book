#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D gbuffer;                   // the first pass's picture (Previous Render Pass)
out vec4 fragColor;

mat4 perspective(float fovy, float aspect, float n, float f) {
    float k = 1.0 / tan(0.5 * fovy);
    return mat4(k / aspect, 0.0, 0.0, 0.0,
                0.0, k, 0.0, 0.0,
                0.0, 0.0, (f + n) / (n - f), -1.0,
                0.0, 0.0, 2.0 * f * n / (n - f), 0.0);
}
mat4 lookAt(vec3 eye, vec3 target) {
    vec3 back = normalize(eye - target);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), back));
    vec3 top = cross(back, right);
    return mat4(right.x, top.x, back.x, 0.0,
                right.y, top.y, back.y, 0.0,
                right.z, top.z, back.z, 0.0,
                -dot(right, eye), -dot(top, eye), -dot(back, eye), 1.0);
}
const vec3 EYE = vec3(0.0, 4.0, 8.0);
const vec3 TARGET = vec3(0.0, 0.0, 0.0);
const float FOV = 0.6981;                    // 40 degrees
const int BALLS = 24;
vec3 ballCenter(int k) {                     // a 6 x 4 grid of balls, bobbing
    vec2 g = vec2(float(k % 6) - 2.5, float(k / 6) - 1.5);
    return vec3(1.2 * g.x, 0.45 + 0.1 * sin(2.0 * time + float(k)), 1.2 * g.y);
}
const int LIGHTS = 48;

vec3 octDecode(vec2 e) {
    vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
    if (n.z < 0.0) n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
    return normalize(n);
}
vec3 lightPos(int k) {                       // small lamps, wandering between the balls
    float a = float(k) * 2.399;              // the golden angle spreads them evenly
    float r = 0.8 + 3.6 * fract(float(k) * 0.618);
    return vec3(r * cos(a + 0.3 * time * (1.0 + 0.1 * float(k % 3))), 0.25 + 0.2 * sin(time + float(k)), r * sin(a + 0.3 * time));
}
vec3 lightColor(int k) { return 0.6 + 0.4 * cos(6.2832 * (float(k) * 0.13 + vec3(0.0, 0.33, 0.67))); }

void main(void) {
    vec4 g = texelFetch(gbuffer, ivec2(gl_FragCoord.xy), 0);
    vec3 col = pow(vec3(0.05, 0.06, 0.1), vec3(2.2));
    if (g.w > 0.5) {
        int material = int(g.w + 0.5) - 1;
        vec3 n = octDecode(g.xy);
        // where this pixel is, from its depth: along the ray through the pixel
        vec2 ndc = 2.0 * gl_FragCoord.xy / resolution - 1.0;
        float t = tan(0.5 * FOV);
        vec3 p = vec3(ndc.x * t * resolution.x / resolution.y, ndc.y * t, -1.0) * g.z;
        vec3 albedo = material == 0 ? vec3(0.35) : 0.5 + 0.45 * cos(6.2832 * (float(material) * 0.2 + vec3(0.0, 0.33, 0.67)));
        mat4 view = lookAt(EYE, TARGET);
        col = albedo * 0.02;
        for (int k = 0; k < LIGHTS; k++) {   // every lamp, for every pixel, whatever the number of objects
            vec3 L = (view * vec4(lightPos(k), 1.0)).xyz - p;
            float d2 = dot(L, L);
            float reach = max(1.0 - d2 / 2.5, 0.0);   // each lamp lights a ball of radius sqrt(2.5)
            col += albedo * lightColor(k) * max(dot(n, L / sqrt(d2)), 0.0) * reach * reach * 0.35 / (d2 + 0.05);
        }
    }
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
