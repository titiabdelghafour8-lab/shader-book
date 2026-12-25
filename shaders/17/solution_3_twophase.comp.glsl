#version 430
// Chapter 17, solution 3: culling in two phases, with no frame of delay. Run once with phase = 1, draw,
// build the pyramid from that drawing, then run with phase = 2 and draw again, into the same picture.
// Phase 1 keeps what was drawn last frame and is still in view: it is likely still in front.
// Phase 2 tests every building in view against the pyramid of this frame's phase 1 drawing, and draws
// those that pass and were not drawn yet. Its verdict, for all of them, is what phase 1 keeps next frame:
// otherwise a building kept once would be kept forever.
layout(local_size_x = 64) in;

struct Building { vec4 place; };                  // x, z of its center, half width, height
layout(std430, binding = 0) readonly buffer Buildings { Building buildings[]; };
layout(std430, binding = 1) buffer Command {      // the layout of an indirect draw, read by the GPU itself
    uint count;          // indices per instance: 36 for a box
    uint instanceCount;  // how many instances: this shader counts them
    uint firstIndex;
    int  baseVertex;
    uint baseInstance;
};
layout(std430, binding = 2) writeonly buffer Visible { uint visible[]; };
layout(std430, binding = 3) buffer Status { uint status[]; };              // 0 outside, 1 hidden, 2 drawn: last frame's, then this one's
layout(std430, binding = 4) buffer Phase { uint early[]; };               // 1: drawn in phase 1, 2: outside the view
layout(binding = 0) uniform sampler2D pyramid;    // last frame's depth: level k holds the farthest depth of 2^k x 2^k pixels

uniform mat4 viewProj;
uniform vec4 planes[6];                           // the frustum's six planes, normals pointing in, |n| = 1
uniform int total;
uniform int phase;

void main(void) {
    uint id = gl_GlobalInvocationID.x;
    if (id >= uint(total)) return;
    vec4 b = buildings[id].place;
    vec3 lo = vec3(b.x - b.z, 0.0, b.y - b.z), hi = vec3(b.x + b.z, b.w, b.y + b.z);
    vec3 center = 0.5 * (lo + hi);
    float radius = 0.5 * length(hi - lo);

    // 1. The frustum: one dot product per plane. Outside one plane = outside the view.
    if (phase == 2 && early[id] == 2u) return;        // already known to be outside
    for (int k = 0; k < 6; k++)
        if (dot(planes[k].xyz, center) + planes[k].w < -radius) { status[id] = 0u; early[id] = 2u; return; }
    if (phase == 1) {
        early[id] = 0u;
        if (status[id] == 2u) { early[id] = 1u; visible[atomicAdd(instanceCount, 1u)] = id; }
        return;
    }

    // 2. Occlusion: the box's nearest depth against the farthest depth already drawn over its rectangle.
    {
        vec2 smin = vec2(1e9), smax = vec2(-1e9); float zmin = 1.0; bool behind = false;
        for (int c = 0; c < 8; c++) {
            vec3 corner = vec3((c & 1) == 0 ? lo.x : hi.x, (c & 2) == 0 ? lo.y : hi.y, (c & 4) == 0 ? lo.z : hi.z);
            vec4 clip = viewProj * vec4(corner, 1.0);
            if (clip.w <= 0.0) { behind = true; break; }
            vec3 ndc = clip.xyz / clip.w;
            smin = min(smin, ndc.xy); smax = max(smax, ndc.xy);
            zmin = min(zmin, 0.5 * ndc.z + 0.5);
        }
        if (!behind) {
            vec2 size = vec2(textureSize(pyramid, 0));
            vec2 pmin = clamp((0.5 * smin + 0.5) * size, vec2(0.0), size - 1.0);
            vec2 pmax = clamp((0.5 * smax + 0.5) * size, vec2(0.0), size - 1.0);
            // the level where the rectangle spans at most 2 x 2 texels
            float level = ceil(log2(max(max(pmax.x - pmin.x, pmax.y - pmin.y), 1.0)));
            int L = int(clamp(level, 0.0, float(textureQueryLevels(pyramid) - 1)));
            ivec2 a = ivec2(pmin) >> L, z = ivec2(pmax) >> L;
            float far = 0.0;
            for (int y = a.y; y <= z.y; y++)
                for (int x = a.x; x <= z.x; x++)
                    far = max(far, texelFetch(pyramid, ivec2(x, y), L).r);
            if (zmin > far) { status[id] = 1u; return; }
        }
    }

    // 3. Kept: take the next place in the list, unless phase 1 has drawn it already.
    status[id] = 2u;
    if (early[id] == 1u) return;
    uint slot = atomicAdd(instanceCount, 1u);
    visible[slot] = id;
}
