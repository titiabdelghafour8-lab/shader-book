// inputs: float2 UV, float Time, float Aspect
// output: float3
// 1_rings, as the code of an Unreal Custom node. Add the three inputs with these names; connect UV to a
// TexCoord node, Time to a Time node, Aspect to a constant (the surface's width over its height); set
// Output Type to Float 3 and connect the node to Emissive Color of an Unlit material.
// Changes from KodeLife: HLSL's names, a mod of our own, and the code is the body of a function: it ends
// with return. If the petals turn the other way, your UV's y points the other way: use 1 - UV.y.
float2 p = (UV * 2.0 - 1.0) * float2(Aspect, 1.0);
float r = length(p), a = atan2(p.y, p.x);
float x = 8.0 * r - 2.0 * Time;
float rings = x - floor(x);                                  // GLSL's mod(x, 1), not fmod
float petals = 0.5 + 0.5 * cos(6.0 * a + 4.0 * r - Time);
float band = smoothstep(0.35, 0.45, abs(rings - 0.5));
float3 col = lerp(float3(0.12, 0.16, 0.35), float3(1.0, 0.62, 0.25), petals * exp(-1.2 * r));
col *= 1.0 - 0.6 * band;
return col;
