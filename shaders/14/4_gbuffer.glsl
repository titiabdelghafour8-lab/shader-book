#version 150
uniform float time;
uniform vec2 resolution;
in vec3 v_normal;
in float v_depth;
flat in int v_material;
out vec4 fragColor;

// a unit vector, folded onto a square: the octahedron's eight faces, unfolded (two numbers instead of three)
vec2 octEncode(vec3 n) {
    n /= abs(n.x) + abs(n.y) + abs(n.z);
    vec2 s = vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
    return n.z >= 0.0 ? n.xy : (1.0 - abs(n.yx)) * s;
}

void main(void) {
    // no light here: only what the lighting pass will need, in one float picture
    fragColor = vec4(octEncode(normalize(v_normal)), v_depth, float(v_material) + 1.0);   // + 1: 0 means sky
}
