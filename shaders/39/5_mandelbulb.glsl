#version 150
uniform float time;
uniform vec2 resolution;
uniform vec4 mouse;              // KodeLife: Mouse Simple, vec4, Drag + Start, in pixels
out vec4 fragColor;

// The Mandelbulb (Daniel White and Paul Nylander, 2009): the Mandelbrot iteration z -> z^8 + c, in 3D,
// with the 8th power of a point defined in spherical coordinates: raise the distance to the 8th power,
// multiply both angles by 8. Drawn by ray marching, with a distance estimate built from the derivative of
// the iteration, as for the 2D set; slowly turning; colored by how close each orbit came to the origin.
const float POWER = 8.0;

// The distance estimate, and in trap the smallest |z|^2 met along the orbit (for the color).
float bulb(vec3 c, out float trap) {
    vec3 z = c;
    float dr = 1.0, r = length(z);
    trap = 1e9;
    for (int i = 0; i < 10; i++) {
        r = length(z);
        if (r > 2.0) break;
        if (i > 0) trap = min(trap, dot(z, z));
        float theta = acos(clamp(z.z / r, -1.0, 1.0)), phi = atan(z.y, z.x);
        dr = POWER * pow(r, POWER - 1.0) * dr + 1.0;            // |dz/dc|, grown by the chain rule
        float rn = pow(r, POWER);
        z = rn * vec3(sin(POWER * theta) * cos(POWER * phi), sin(POWER * theta) * sin(POWER * phi), cos(POWER * theta)) + c;
    }
    return 0.5 * log(r) * r / dr;
}

void main(void) {
    vec2 uv = (gl_FragCoord.xy - 0.5 * resolution) / resolution.y;
    float a = 0.15 * time;
    vec3 ro = vec3(2.3 * sin(a), 0.9, 2.3 * cos(a)), ta = vec3(0.0);
    vec3 fw = normalize(ta - ro), rt = normalize(cross(fw, vec3(0, 1, 0))), up = cross(rt, fw);
    vec3 rd = normalize(fw + 1.2 * (uv.x * rt + uv.y * up));
    vec3 col = mix(vec3(0.02, 0.02, 0.05), vec3(0.12, 0.1, 0.2), uv.y + 0.5);
    // Start on the sphere of radius 1.3 that holds the bulb.
    float b = dot(ro, rd), h = b * b - dot(ro, ro) + 1.69;
    if (h > 0.0) {
        float t = max(-b - sqrt(h), 0.0), tEnd = -b + sqrt(h), trap;
        int i;
        bool hit = false;
        for (i = 0; i < 160; i++) {
            float d = bulb(ro + t * rd, trap);
            if (d < 4e-4 * t) { hit = true; break; }
            t += d;
            if (t > tEnd) break;
        }
        if (hit) {
            vec3 p = ro + t * rd;
            vec2 e = vec2(5e-4 * t, 0.0);
            float tr;
            vec3 n = normalize(vec3(bulb(p + e.xyy, tr) - bulb(p - e.xyy, tr), bulb(p + e.yxy, tr) - bulb(p - e.yxy, tr), bulb(p + e.yyx, tr) - bulb(p - e.yyx, tr)));
            vec3 l = normalize(vec3(0.6, 0.7, 0.4));
            float occ = 1.0 - float(i) / 160.0;                  // many steps: a crease or a hollow; darker
            vec3 base = mix(vec3(0.9, 0.55, 0.25), vec3(0.25, 0.45, 0.9), smoothstep(0.7, 1.1, sqrt(trap)));
            col = base * (0.15 + 0.85 * max(dot(n, l), 0.0)) * (0.3 + 0.7 * occ * occ);
            col += 0.25 * pow(max(dot(reflect(-l, n), -rd), 0.0), 20.0);
        }
    }
    fragColor = vec4(pow(col, vec3(0.9)), 1.0);
}
