#version 410
uniform float time;
uniform vec2 resolution;
in vec4 a_position;
in vec3 a_normal;
in vec2 a_texcoord;
out vec3 vg_pos;                             // to the geometry shader, one per corner
out vec3 vg_normal;
out vec2 vg_uv;
flat out int vg_instance;

void main(void) {
    vg_pos = a_position.xyz;
    vg_normal = a_normal;
    vg_uv = a_texcoord;
    vg_instance = gl_InstanceID;
    gl_Position = a_position;                // not used: the geometry shader writes its own
}
