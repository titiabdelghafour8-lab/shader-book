#version 430
// How many pixels of a picture have each brightness, in 64 bins. Many threads add to the same bin
// at once, so they must use atomicAdd: a read, an add and a write that nobody can cut in two.
layout(local_size_x = 16, local_size_y = 16) in;
layout(rgba8) uniform readonly image2D picture;
layout(r32ui) uniform uimage2D bins;               // 64 x 1 counters

shared uint local[64];                             // first, each group counts in its own shared bins

void main(void) {
    uint t = gl_LocalInvocationIndex;
    if (t < 64u) local[t] = 0u;
    barrier();
    ivec2 p = ivec2(gl_GlobalInvocationID.xy);
    if (all(lessThan(p, imageSize(picture)))) {
        vec3 c = imageLoad(picture, p).rgb;
        float y = dot(c, vec3(0.2126, 0.7152, 0.0722));   // brightness (chapter 2's luminance, on screen numbers)
        atomicAdd(local[min(uint(y * 64.0), 63u)], 1u);
    }
    barrier();
    if (t < 64u && local[t] > 0u) imageAtomicAdd(bins, ivec2(t, 0), local[t]);   // then one add per bin per group
}
