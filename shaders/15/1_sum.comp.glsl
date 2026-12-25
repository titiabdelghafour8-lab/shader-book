#version 430
// Adds 1024 x 1024 numbers: each group of 1024 threads adds one row, in 10 steps, in shared memory,
// and writes the row's sum. Run one group again on the 1024 row sums, put in one row, and you have the total:
// 20 steps in all.
layout(local_size_x = 1024) in;
layout(r32f) uniform readonly image2D numbers;    // the input: 1024 rows of 1024
layout(r32f) uniform writeonly image2D sums;      // the output: one number per row, in column 0

shared float part[1024];                           // memory that the 1024 threads of a group share

void main(void) {
    uint i = gl_LocalInvocationID.x, row = gl_WorkGroupID.x;
    part[i] = imageLoad(numbers, ivec2(i, row)).r;
    barrier();                                     // wait until every thread of the group has written
    for (uint halfSize = 512u; halfSize > 0u; halfSize >>= 1) {   // 512 pairs, then 256, ... then 1: 10 steps
        if (i < halfSize) part[i] += part[i + halfSize];
        barrier();
    }
    if (i == 0u) imageStore(sums, ivec2(0, row), vec4(part[0]));
}
