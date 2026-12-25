shader_type canvas_item;

// 1_rings, in Godot 4's shading language. Use it in a ShaderMaterial on a ColorRect that covers the screen.
// Two changes from KodeLife: the built-in names (TIME, FRAGCOORD, COLOR), and the direction of y: in 2D,
// Godot's FRAGCOORD starts at the top left, KodeLife's at the bottom left.
void fragment() {
    vec2 res = 1.0 / SCREEN_PIXEL_SIZE;                     // the screen's size in pixels
    vec2 frag = vec2(FRAGCOORD.x, res.y - FRAGCOORD.y);     // y upward, as in KodeLife
    vec2 p = (2.0 * frag - res) / res.y;
    float r = length(p), a = atan(p.y, p.x);
    float rings = mod(8.0 * r - 2.0 * TIME, 1.0);
    float petals = 0.5 + 0.5 * cos(6.0 * a + 4.0 * r - TIME);
    float band = smoothstep(0.35, 0.45, abs(rings - 0.5));
    vec3 col = mix(vec3(0.12, 0.16, 0.35), vec3(1.0, 0.62, 0.25), petals * exp(-1.2 * r));
    col *= 1.0 - 0.6 * band;
    COLOR = vec4(col, 1.0);
}
