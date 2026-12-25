#version 410
uniform float time;
uniform vec2 resolution;
in vec4 a_position;
in vec3 a_normal;
in vec2 a_texcoord;
out vec3 vc_pos;

void main(void) {
    vc_pos = a_position.xyz;
    gl_Position = a_position;
}
