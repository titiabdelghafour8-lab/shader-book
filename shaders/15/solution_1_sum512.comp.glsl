#version 430
// The same row sum with 512 threads: each first adds two numbers, then 9 steps. Half the threads, one step fewer.
layout(local_size_x = 512) in;
layout(r32f) uniform readonly image2D numbers;
layout(r32f) uniform writeonly image2D sums;

shared float part[512];

void main(void) {
    uint i = gl_LocalInvocationID.x, row = gl_WorkGroupID.x;
    part[i] = imageLoad(numbers, ivec2(i, row)).r + imageLoad(numbers, ivec2(i + 512u, row)).r;
    barrier();
    for (uint halfSize = 256u; halfSize > 0u; halfSize >>= 1) {
        if (i < halfSize) part[i] += part[i + halfSize];
        barrier();
    }
    if (i == 0u) imageStore(sums, ivec2(0, row), vec4(part[0]));
}
