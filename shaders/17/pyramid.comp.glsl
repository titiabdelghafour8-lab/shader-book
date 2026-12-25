#version 430
// Chapter 17: one level of the depth pyramid. Each texel of level k+1 keeps the farthest of the four
// texels of level k that it covers: a box nearer than that is in front of everything there.
layout(local_size_x = 8, local_size_y = 8) in;
layout(r32f, binding = 0) readonly uniform image2D finer;
layout(r32f, binding = 1) writeonly uniform image2D coarser;

void main(void) {
    ivec2 p = ivec2(gl_GlobalInvocationID.xy);
    if (any(greaterThanEqual(p, imageSize(coarser)))) return;
    ivec2 q = 2 * p;
    float d = max(max(imageLoad(finer, q).r, imageLoad(finer, q + ivec2(1, 0)).r),
                  max(imageLoad(finer, q + ivec2(0, 1)).r, imageLoad(finer, q + ivec2(1, 1)).r));
    imageStore(coarser, p, vec4(d));
}
