shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// The shield of 6_shield, in Godot 4, on a SphereMesh. Added on top of the scene (blend_add), drawn on both
// sides (cull_disabled), writing no depth, so that it never hides what's inside. The script shield_hit.gd
// sets hit_dir and hit_age when you click on it.

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 shield_color : source_color = vec3(0.25, 0.65, 1.0);
uniform vec3 hit_dir = vec3(0.0, 1.0, 0.0);   // where the last hit landed, from the center, in the sphere's own coordinates
uniform float hit_age = 100.0;                // seconds since that hit

varying vec3 object_dir;

float hexEdge(vec2 p) {
    const vec2 s = vec2(1.0, 1.7320508);
    vec2 a = mod(p, s) - 0.5 * s, b = mod(p - 0.5 * s, s) - 0.5 * s;
    vec2 g = dot(a, a) < dot(b, b) ? a : b;
    vec2 h = abs(g);
    return 0.5 - max(dot(h, s * 0.5), h.x);
}

void vertex() {
    object_dir = normalize(VERTEX);
}

void fragment() {
    vec3 n = normalize(object_dir);
    float fres = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
    vec2 sp = vec2(atan(n.z, n.x) * 3.0, asin(clamp(n.y, -1.0, 1.0)) * 6.0);
    float hex = smoothstep(0.06, 0.0, hexEdge(sp));

    // Where the scene is just behind this point of the shield: the depth texture holds what's behind.
    float depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
    vec4 upos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
    float behind_z = upos.z / upos.w;
    float thick = VERTEX.z - behind_z;                     // distance to the scene behind, along view z
    float cut = thick > 0.0 ? exp(-10.0 * thick) : 0.0;

    float ang = acos(clamp(dot(n, normalize(hit_dir)), -1.0, 1.0));
    float ripple = smoothstep(0.12, 0.0, abs(ang - 1.6 * hit_age)) * exp(-1.5 * hit_age)
                 + 2.0 * exp(-20.0 * ang) * exp(-4.0 * hit_age);

    ALBEDO = shield_color * (0.06 + 0.9 * fres + 0.25 * hex * (0.3 + fres) + 1.2 * cut + ripple);
}
