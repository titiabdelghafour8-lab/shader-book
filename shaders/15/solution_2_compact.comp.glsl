#version 430
// Keep only the even numbers of a row of 1024, packed to the left, in order: stream compaction.
// Each kept number's place is the count of kept numbers before it: an exclusive prefix sum of 0s and 1s.
layout(local_size_x = 1024) in;
layout(r32f) uniform readonly image2D numbers;
layout(r32f) uniform writeonly image2D kept;      // the kept numbers, then -1 in the rest of the row

shared uint a[2][1024];

void main(void) {
    uint i = gl_LocalInvocationID.x, row = gl_WorkGroupID.x;
    float x = imageLoad(numbers, ivec2(i, row)).r;
    uint keep = (mod(x, 2.0) == 0.0) ? 1u : 0u;
    a[0][i] = keep;
    barrier();
    uint from = 0u;
    for (uint step = 1u; step < 1024u; step <<= 1) {          // inclusive scan, as in 2_scan
        a[1u - from][i] = a[from][i] + (i >= step ? a[from][i - step] : 0u);
        barrier();
        from = 1u - from;
    }
    uint before = a[from][i] - keep;                           // exclusive: the kept ones strictly before i
    uint total = a[from][1023];
    imageStore(kept, ivec2(i, row), vec4(-1.0));              // first fill with -1...
    memoryBarrierImage();                                      // make the -1s visible to the group, then wait
    barrier();
    if (keep == 1u) imageStore(kept, ivec2(before, row), vec4(x));   // ...then each kept number to its place
}
