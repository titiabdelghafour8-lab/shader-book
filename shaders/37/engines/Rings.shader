// 1_rings, for Unity's Universal Render Pipeline (URP). Save as Rings.shader, make a material with it,
// put the material on a quad, and set Aspect to the quad's width divided by its height.
// Changes from KodeLife: HLSL's names (float3, lerp, frac, atan2), _Time.y for the time, the mesh's uv
// instead of the pixel's position, and a mod of our own: HLSL's fmod keeps the sign of x, GLSL's mod doesn't.
Shader "Book/Rings"
{
    Properties
    {
        _Aspect ("Aspect", Float) = 1.0
    }
    SubShader
    {
        Tags { "RenderType" = "Opaque" "RenderPipeline" = "UniversalPipeline" }
        Pass
        {
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            struct Attributes { float4 positionOS : POSITION; float2 uv : TEXCOORD0; };
            struct Varyings { float4 positionHCS : SV_POSITION; float2 uv : TEXCOORD0; };

            CBUFFER_START(UnityPerMaterial)
                float _Aspect;
            CBUFFER_END

            float glslMod(float x, float y) { return x - y * floor(x / y); }

            Varyings vert(Attributes IN)
            {
                Varyings OUT;
                OUT.positionHCS = TransformObjectToHClip(IN.positionOS.xyz);
                OUT.uv = IN.uv;
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float t = _Time.y;
                float2 p = (IN.uv * 2.0 - 1.0) * float2(_Aspect, 1.0);
                float r = length(p), a = atan2(p.y, p.x);
                float rings = glslMod(8.0 * r - 2.0 * t, 1.0);
                float petals = 0.5 + 0.5 * cos(6.0 * a + 4.0 * r - t);
                float band = smoothstep(0.35, 0.45, abs(rings - 0.5));
                float3 col = lerp(float3(0.12, 0.16, 0.35), float3(1.0, 0.62, 0.25), petals * exp(-1.2 * r));
                col *= 1.0 - 0.6 * band;
                return half4(col, 1.0);
            }
            ENDHLSL
        }
    }
}
