shader_type spatial;
render_mode unshaded, cull_back;

// The water of 3_water, in Godot 4. Put it on a MeshInstance3D with a PlaneMesh of, say, 20 by 20 m,
// subdivided 200 times each way (the waves move the vertices, so the mesh needs vertices to move), and
// give the scene something under the water: a floor that rises to a beach.
// Same terms as in KodeLife: what lies behind, dimmed by the thickness of water; the sky's reflection,
// weighted by Fresnel; the sun's highlight; foam where the water is thin. What differs is where "behind"
// comes from: here, the screen texture and the depth texture, which hold what Godot drew before the water.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 sun_direction = vec3(0.6, 0.5, -0.6);
uniform vec3 deep_color : source_color = vec3(0.02, 0.18, 0.25);

varying vec3 world_pos;

float waves(vec2 p, float t) {
    return 0.06 * sin(dot(p, vec2(0.8, 0.6)) * 3.0 + 1.6 * t)
         + 0.04 * sin(dot(p, vec2(-0.5, 0.86)) * 5.0 + 2.1 * t)
         + 0.02 * sin(dot(p, vec2(0.95, -0.3)) * 9.0 + 3.0 * t);
}
vec2 wavesGradient(vec2 p, float t) {
    return 0.06 * 3.0 * cos(dot(p, vec2(0.8, 0.6)) * 3.0 + 1.6 * t) * vec2(0.8, 0.6)
         + 0.04 * 5.0 * cos(dot(p, vec2(-0.5, 0.86)) * 5.0 + 2.1 * t) * vec2(-0.5, 0.86)
         + 0.02 * 9.0 * cos(dot(p, vec2(0.95, -0.3)) * 9.0 + 3.0 * t) * vec2(0.95, -0.3);
}
vec3 sky(vec3 d) { return mix(vec3(0.75, 0.82, 0.9), vec3(0.3, 0.5, 0.85), clamp(d.y * 1.5, 0.0, 1.0)); }

// The scene behind a screen position, in view space, from the depth texture (as in Godot's docs).
vec3 behindAt(vec2 uv, mat4 inv_projection) {
    float depth = textureLod(depth_texture, uv, 0.0).r;
    vec4 upos = inv_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
    return upos.xyz / upos.w;
}

void vertex() {
    // Waves in world coordinates, so that two water meshes side by side match.
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    VERTEX.y += waves(world_pos.xz, TIME);
    vec2 g = wavesGradient(world_pos.xz, TIME);
    NORMAL = normalize(vec3(-g.x, 1.0, -g.y));
}

void fragment() {
    vec3 n_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
    vec3 v_world = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);

    // 1. What lies behind, shifted by the waves; if the shifted point is in front of the water, don't shift.
    vec2 uv = SCREEN_UV + 0.03 * n_world.xz;
    vec3 behind_pos = behindAt(uv, INV_PROJECTION_MATRIX);
    if (behind_pos.z > VERTEX.z) { uv = SCREEN_UV; behind_pos = behindAt(uv, INV_PROJECTION_MATRIX); }
    float thick = length(behind_pos - VERTEX);
    vec3 behind = textureLod(screen_texture, uv, 0.0).rgb * exp(-vec3(1.6, 0.6, 0.45) * thick);
    behind = mix(deep_color, behind, exp(-0.8 * thick));

    // 2. Fresnel, by Schlick's approximation, between what's behind and the sky's reflection.
    float fres = 0.02 + 0.98 * pow(1.0 - max(dot(n_world, v_world), 0.0), 5.0);
    vec3 col = mix(behind, sky(reflect(-v_world, n_world)), fres);

    // 3. The sun, and the foam.
    col += vec3(1.0, 0.95, 0.85) * pow(max(dot(reflect(-normalize(sun_direction), n_world), v_world), 0.0), 200.0) * 2.0;
    float foam = smoothstep(0.25, 0.0, thick - 0.03 * sin(20.0 * world_pos.z + 3.0 * TIME) - 0.05 * sin(7.0 * world_pos.z - TIME));
    col = mix(col, vec3(0.95), 0.85 * foam);

    ALBEDO = col;
    ALPHA = 1.0;    // writing ALPHA puts the water among transparent things, drawn after what's behind it
}
