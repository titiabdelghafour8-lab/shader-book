shader_type spatial;
render_mode cull_disabled;

// The dissolve of 5_dissolve, in Godot 4, on any mesh. Animate threshold from 0 (whole) to 1 (gone), from a
// script or an AnimationPlayer. The noise is fixed to the object (its own coordinates, not the world's),
// so the holes stay put when the object moves. Culling is off, so that through a hole you see the inside of
// the far side, drawn darker.

uniform float threshold : hint_range(0.0, 1.0) = 0.3;
uniform float edge_width = 0.06;
uniform vec3 edge_color : source_color = vec3(1.0, 0.4, 0.1);
uniform float edge_energy = 3.0;
uniform vec3 color : source_color = vec3(0.75, 0.72, 0.68);

varying vec3 object_pos;

float hash3(vec3 i) {
    uvec3 u = uvec3(ivec3(i) + 32768);
    uint h = u.x * 73856093u ^ u.y * 19349663u ^ u.z * 83492791u;
    h = (h ^ (h >> 13u)) * 1274126177u;
    return float(h ^ (h >> 16u)) / 4294967295.0;
}
float smoothNoise(vec3 p) {
    vec3 i = floor(p), f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
               mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float dissolveNoise(vec3 p) { return 0.65 * smoothNoise(3.0 * p) + 0.35 * smoothNoise(7.0 * p + 11.0); }

void vertex() {
    object_pos = VERTEX;                      // in the object's own coordinates
}

void fragment() {
    float n = dissolveNoise(object_pos);
    if (n < threshold) discard;               // gone
    float edge = 1.0 - smoothstep(0.0, edge_width, n - threshold);
    ALBEDO = FRONT_FACING ? color : vec3(0.3, 0.12, 0.08);
    EMISSION = edge_color * edge_energy * edge;
}
