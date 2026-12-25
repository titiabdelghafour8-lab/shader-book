#version 430
// Sorts 1024 numbers with Batcher's bitonic network: a fixed list of compare-and-swaps, the same for
// any input, so 512 threads can do 512 of them at once. 55 rounds for 1024 = 2^10 numbers.
layout(local_size_x = 512) in;
layout(r32f) uniform image2D keys;                // one row of 1024 numbers per group, sorted in place

shared float k[1024];

void main(void) {
    uint t = gl_LocalInvocationID.x, row = gl_WorkGroupID.x;
    k[t] = imageLoad(keys, ivec2(t, row)).r;
    k[t + 512u] = imageLoad(keys, ivec2(t + 512u, row)).r;
    barrier();
    for (uint size = 2u; size <= 1024u; size <<= 1) {          // merge sorted runs of size/2 into runs of size
        for (uint gap = size >> 1; gap > 0u; gap >>= 1) {
            // thread t compares the pair (a, a + gap): a is t with a 0 slipped in at the gap's bit
            uint a = 2u * t - (t & (gap - 1u));
            uint b = a + gap;
            bool up = (a & size) == 0u;                         // runs alternate up and down
            float x = k[a], y = k[b];
            if ((x > y) == up) { k[a] = y; k[b] = x; }
            barrier();
        }
    }
    imageStore(keys, ivec2(t, row), vec4(k[t]));
    imageStore(keys, ivec2(t + 512u, row), vec4(k[t + 512u]));
}
