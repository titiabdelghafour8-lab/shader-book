#version 430
// A work-efficient prefix sum: an up-sweep builds the tree of partial sums, as in 1_sum, and a
// down-sweep hands each node the sum of everything to its left. About 2n additions instead of n log n.
// Exclusive: out[i] = in[0] + ... + in[i - 1]. 512 threads, 1024 numbers.
layout(local_size_x = 512) in;
layout(r32f) uniform readonly image2D numbers;
layout(r32f) uniform writeonly image2D scanned;

shared float t[1024];

void main(void) {
    uint i = gl_LocalInvocationID.x, row = gl_WorkGroupID.x;
    t[2u * i] = imageLoad(numbers, ivec2(2u * i, row)).r;
    t[2u * i + 1u] = imageLoad(numbers, ivec2(2u * i + 1u, row)).r;
    uint offset = 1u;
    for (uint d = 512u; d > 0u; d >>= 1) {                    // up-sweep: sums of 2, 4, 8, ... numbers
        barrier();
        if (i < d) {
            uint a = offset * (2u * i + 1u) - 1u, b = offset * (2u * i + 2u) - 1u;
            t[b] += t[a];
        }
        offset <<= 1;
    }
    if (i == 0u) t[1023] = 0.0;                                // the root gets "nothing to its left"
    for (uint d = 1u; d < 1024u; d <<= 1) {                    // down-sweep
        offset >>= 1;
        barrier();
        if (i < d) {
            uint a = offset * (2u * i + 1u) - 1u, b = offset * (2u * i + 2u) - 1u;
            float left = t[a];
            t[a] = t[b];                                       // the left child gets what its parent got
            t[b] += left;                                      // the right child also gets the left child's sum
        }
    }
    barrier();
    imageStore(scanned, ivec2(2u * i, row), vec4(t[2u * i]));
    imageStore(scanned, ivec2(2u * i + 1u, row), vec4(t[2u * i + 1u]));
}
