#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

// A city from above, and a camera in the middle that turns. Each building is tested as a circle against
// the four sides of the view: left, right, near, far. One dot product per side. Blue: kept. Grey: culled.
const float HALF = 0.6;           // half the field of view, in radians (about 34 degrees)
const float NEAR = 0.6, FAR = 7.0, R = 0.495;   // R: the circle around a building of half width 0.35

vec2 rot(vec2 v, float a) { return vec2(cos(a) * v.x - sin(a) * v.y, sin(a) * v.x + cos(a) * v.y); }

bool kept(vec2 c, vec2 d) {
    vec2 nRight = rot(d, 1.5708 - HALF), nLeft = rot(d, HALF - 1.5708);   // the sides' normals, pointing in
    if (dot(nRight, c) < -R) return false;
    if (dot(nLeft, c) < -R) return false;
    if (dot(d, c) - NEAR < -R) return false;
    if (FAR - dot(d, c) < -R) return false;
    return true;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y * 10.0;  // world units, camera at 0
    vec2 d = vec2(cos(0.35 * time), sin(0.35 * time));
    vec3 col = vec3(0.97, 0.96, 0.93);
    vec2 cell = floor(p + 0.5);
    float px = 20.0 / resolution.y;
    if (length(cell) > 0.5 && all(lessThan(abs(p - cell), vec2(0.35)))) {
        bool k = kept(cell, d);
        col = k ? vec3(0.2, 0.35, 0.65) : vec3(0.72);
        if (abs(length(p - cell) - R) < px && k) col = vec3(0.2, 0.35, 0.65);
    }
    if (length(cell) > 0.5 && abs(length(p - cell) - R) < 0.6 * px && kept(cell, d)) col = vec3(0.5, 0.6, 0.8);
    // the view: two sides from the camera, and the near and far arcs
    float side = min(abs(dot(rot(d, 1.5708 - HALF), p)), abs(dot(rot(d, HALF - 1.5708), p)));
    float along = dot(d, p), across = abs(dot(rot(d, 1.5708), p));
    bool inside = along > 0.0 && across < along * tan(HALF);
    if (inside && along < FAR + px && (side < px || abs(along - NEAR) < px && across < NEAR * tan(HALF) || abs(along - FAR) < px)) col = vec3(0.85, 0.25, 0.2);
    if (length(p) < 0.18) col = vec3(0.85, 0.25, 0.2);
    fragColor = vec4(col, 1.0);
}
