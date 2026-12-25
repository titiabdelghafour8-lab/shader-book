#version 430
// Chapter 17: one box per instance. Instance number k draws building visible[k], from the list that the
// culling shader wrote. With useList = 0 (the map), instance k draws building k.
layout(location = 0) in vec3 position;            // the unit box: x, z in -1..1, y in 0..1
layout(location = 1) in vec3 normal;
struct Building { vec4 place; };
layout(std430, binding = 0) readonly buffer Buildings { Building buildings[]; };
layout(std430, binding = 2) readonly buffer Visible { uint visible[]; };
layout(std430, binding = 3) readonly buffer Status { uint status[]; };
uniform mat4 viewProj;
uniform int useList;
out vec3 worldPos, worldNormal;
flat out uint state, which;

void main(void) {
    uint id = useList == 1 ? visible[gl_InstanceID] : uint(gl_InstanceID);
    vec4 b = buildings[id].place;
    worldPos = vec3(b.x + b.z * position.x, b.w * position.y, b.y + b.z * position.z);
    worldNormal = normal;
    state = status[id]; which = id;
    gl_Position = viewProj * vec4(worldPos, 1.0);
}
