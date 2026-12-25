shader_type spatial;
render_mode unshaded, cull_disabled;

// The portal's surface, in Godot 4: put it on a QuadMesh inside the ring. The script portal.gd gives it
// view_texture, the drawing of the other world made by a second camera, and keeps that camera lined up.
// At each pixel, the shader reads the drawing at the same place on the screen (SCREEN_UV), shifted along
// the rim for the swirl, exactly as 4_portal shifts its rays.

uniform sampler2D view_texture : source_color, repeat_disable, filter_linear;
uniform float swirl = 0.04;            // the largest shift, as a fraction of the screen

void fragment() {
    vec2 q = UV * 2.0 - 1.0;           // -1..1 across the quad
    float r = length(q);
    if (r > 1.0) discard;              // a round portal on a square quad
    vec2 dir = q / max(r, 1e-4);
    float rim = smoothstep(0.55, 1.0, r);
    vec2 shift = swirl * rim * vec2(-dir.y, dir.x) * sin(3.0 * TIME + 6.0 * r);
    vec3 col = texture(view_texture, SCREEN_UV + shift).rgb;
    col += vec3(0.3, 0.7, 1.0) * pow(rim, 3.0);
    ALBEDO = col;
}
