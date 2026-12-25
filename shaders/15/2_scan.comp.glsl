#version 430
// Prefix sums of 1024 numbers in one group: out[i] = in[0] + ... + in[i] (inclusive), by Hillis and Steele:
// in step k, every number adds the one 2^k places before it. log2(1024) = 10 steps.
layout(local_size_x = 1024) in;
layout(r32f) uniform readonly image2D numbers;
layout(r32f) uniform writeonly image2D scanned;

shared float a[2][1024];                           // two copies: read one, write the other

void main(void) {
    uint i = gl_LocalInvocationID.x, row = gl_WorkGroupID.x;
    a[0][i] = imageLoad(numbers, ivec2(i, row)).r;
    barrier();
    uint from = 0u;
    for (uint step = 1u; step < 1024u; step <<= 1) {
        a[1u - from][i] = a[from][i] + (i >= step ? a[from][i - step] : 0.0);
        barrier();
        from = 1u - from;
    }
    imageStore(scanned, ivec2(i, row), vec4(a[from][i]));
}
