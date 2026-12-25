// inputs: float3 P
// output: float
// Warm-up: the dissolve's noise in HLSL, as the code of an Unreal Custom node (input P: a position in the
// object's coordinates, for instance from a LocalPosition node divided by 100, since Unreal measures in
// centimeters). Changes from GLSL: uint3 and int3 for uvec3 and ivec3, lerp for mix, frac for fract;
// and the code can't define functions, so the hash is written out for each corner, by a loop.
float3 i = floor(P * 3.0), f = frac(P * 3.0);
float3 g = f * f * (3.0 - 2.0 * f);
float result = 0.0;
for (int octave = 0; octave < 2; octave++) {
    float3 q = octave == 0 ? P * 3.0 : P * 7.0 + 11.0;
    i = floor(q); f = q - i; g = f * f * (3.0 - 2.0 * f);
    float c[8];
    for (int k = 0; k < 8; k++) {
        int3 o = int3(k & 1, (k >> 1) & 1, (k >> 2) & 1);
        uint3 u = uint3(int3(i) + o + 32768);
        uint h = (u.x * 73856093u) ^ (u.y * 19349663u) ^ (u.z * 83492791u);
        h = (h ^ (h >> 13u)) * 1274126177u;
        c[k] = float(h ^ (h >> 16u)) / 4294967295.0;
    }
    float v = lerp(lerp(lerp(c[0], c[1], g.x), lerp(c[2], c[3], g.x), g.y),
                   lerp(lerp(c[4], c[5], g.x), lerp(c[6], c[7], g.x), g.y), g.z);
    result += octave == 0 ? 0.65 * v : 0.35 * v;
}
return result;
