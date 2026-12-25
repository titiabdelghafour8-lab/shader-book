#version 150
uniform float time;
uniform vec2 resolution;
uniform sampler2D gbuffer;
out vec4 fragColor;

vec3 octDecode(vec2 e) {
    vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
    if (n.z < 0.0) n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
    return normalize(n);
}

void main(void) {
    ivec2 i = ivec2(gl_FragCoord.xy);
    vec4 g = texelFetch(gbuffer, i, 0);
    vec3 n = octDecode(g.xy);
    // an edge: a neighbor much farther or nearer, or facing another way, or another object
    float edge = 0.0;
    for (int k = 0; k < 4; k++) {
        ivec2 o = ivec2(k == 0 ? 1 : k == 1 ? -1 : 0, k == 2 ? 1 : k == 3 ? -1 : 0);
        vec4 h = texelFetch(gbuffer, i + o, 0);
        if (abs(h.z - g.z) > 0.05 * g.z || h.w != g.w || dot(octDecode(h.xy), n) < 0.8) edge = 1.0;
    }
    vec3 col = vec3(0.95, 0.93, 0.86);
    if (g.w > 0.5) {
        int material = int(g.w + 0.5) - 1;
        vec3 albedo = material == 0 ? vec3(0.8) : 0.55 + 0.4 * cos(6.2832 * (float(material) * 0.2 + vec3(0.0, 0.33, 0.67)));
        float d = dot(n, normalize(vec3(-0.4, 0.8, 0.5)));
        col = albedo * (d > 0.5 ? 1.0 : d > 0.0 ? 0.7 : 0.45);   // three flat tones, like a drawing
    }
    col = mix(col, vec3(0.05), edge);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
