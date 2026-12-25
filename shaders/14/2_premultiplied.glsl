#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// a tiny 12 x 12 picture: a red disc, opaque inside, transparent outside. Where it is transparent,
// its stored color is black, as many programs save it
vec4 texelStraight(ivec2 i) {
    float inside = length(vec2(i) + 0.5 - 6.0) < 4.5 ? 1.0 : 0.0;
    return vec4(vec3(1.0, 0.25, 0.1) * inside, inside);
}
vec4 texelPremultiplied(ivec2 i) { vec4 c = texelStraight(i); return vec4(c.rgb * c.a, c.a); }

vec4 bilinear(vec2 x, bool premultiplied) {
    x -= 0.5;
    ivec2 i = ivec2(floor(x)); vec2 f = x - floor(x);
    vec4 a = premultiplied ? texelPremultiplied(i) : texelStraight(i);
    vec4 b = premultiplied ? texelPremultiplied(i + ivec2(1, 0)) : texelStraight(i + ivec2(1, 0));
    vec4 c = premultiplied ? texelPremultiplied(i + ivec2(0, 1)) : texelStraight(i + ivec2(0, 1));
    vec4 d = premultiplied ? texelPremultiplied(i + ivec2(1, 1)) : texelStraight(i + ivec2(1, 1));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void main(void) {
    bool right = gl_FragCoord.x > 0.5 * resolution.x;
    vec2 local = gl_FragCoord.xy - vec2(right ? 0.75 : 0.25, 0.5) * resolution;
    float zoom = resolution.y / 14.0 * (1.0 + 0.2 * sin(0.5 * time));
    vec2 x = local / zoom + 6.0;                               // in texels
    vec3 bg = vec3(0.55, 0.75, 1.0);          // a light sky behind the sprite
    vec3 col;
    if (!right) {                            // straight: color and coverage filtered apart, then put together
        vec4 s = bilinear(x, false);
        col = s.rgb * s.a + (1.0 - s.a) * bg;
    } else {                                 // premultiplied: filtered together
        vec4 s = bilinear(x, true);
        col = s.rgb + (1.0 - s.a) * bg;
    }
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.5) col = vec3(1.0);
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
