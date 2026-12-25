#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;
vec3 tone(vec3 x) { return x / (1.0 + x); }      // keeps bright values below 1

// Hair on a head: strands run from the crown down the back, each a thin cylinder far smaller than a
// pixel. A cylinder has no single normal: what matters is the strand's direction T. Left: Kajiya and
// Kay's model: a highlight where T is halfway between the light's and the eye's directions.
// Right: two highlights, as Marschner and colleagues measured: a white one (light reflected off the
// surface, shifted toward the root by the tilted scales of the cuticle) and a colored one (light
// that went in, reflected off the back of the strand, and came out, shifted toward the tip).
const vec3 HAIR = vec3(0.32, 0.14, 0.05);         // the color of light that crosses a strand twice
float hash(float x) { return fract(sin(x * 127.1) * 43758.5453); }
void main(void) {
    vec2 q = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    vec3 ro = vec3(0.0, 0.1, 2.6), rd = normalize(vec3(q, -2.0));
    float a = 0.5 * sin(0.3 * time);                // the head turns a little
    vec3 L = normalize(vec3(0.5 * sin(0.6 * time), 0.3, 0.9));   // from behind the viewer, moving
    vec3 col = vec3(0.012, 0.013, 0.015);
    // the head: a sphere of radius 1; we look at its back
    vec3 oc = ro;
    float b = dot(oc, rd), h = b * b - dot(oc, oc) + 1.0;
    if (h > 0.0) {
        vec3 p = ro + (-b - sqrt(h)) * rd, n = p;
        // turn into the head's own frame
        float c = cos(a), s = sin(a);
        vec3 pl = vec3(c * p.x + s * p.z, p.y, -s * p.x + c * p.z);
        float lon = atan(pl.x, -pl.z), lat = asin(clamp(pl.y, -1.0, 1.0));
        // strands follow the meridians downward, with a slight wave and a per-strand tilt
        float strand = floor(lon * 260.0);
        float wave = 0.15 * sin(lat * 14.0 + hash(strand) * 6.28) + 0.1 * (hash(strand + 7.0) - 0.5);
        vec3 east = normalize(cross(vec3(0.0, 1.0, 0.0), n) + 1e-4);
        vec3 down = normalize(cross(n, east));        // along the meridian, toward the neck: root to tip
        vec3 T = normalize(down + wave * east);
        vec3 V = -rd;
        float sinI = dot(T, L), sinR = dot(T, V);       // sines of the angles to the strand's normal plane
        float cosI = sqrt(max(1.0 - sinI * sinI, 0.0)), cosR = sqrt(max(1.0 - sinR * sinR, 0.0));
        float lit = smoothstep(-0.2, 0.3, dot(n, L));    // the head shadows its own far side
        float gap = 0.6 + 0.4 * hash(strand + 3.0);      // strands differ a little in brightness
        vec3 diffuse = HAIR * cosI;                       // Kajiya-Kay: proportional to sin(T, L)
        vec3 spec;
        if (gl_FragCoord.x < 0.5 * resolution.x) {
            float kk = max(-sinI * sinR + cosI * cosR, 0.0);   // cos of the angle between reflection cone and eye
            spec = vec3(0.4) * pow(kk, 60.0);
        } else {
            // longitudinal angles theta = asin(sin); the half angle, compared with each lobe's shift
            float th = 0.5 * (asin(sinI) + asin(sinR));
            float aR = radians(-7.5), aTRT = radians(11.25), bR = radians(6.0), bTRT = radians(12.0);
            // the sign: + toward the tip, which is "down" here
            float mR = exp(-0.5 * pow((th - aR) / bR, 2.0)), mTRT = exp(-0.5 * pow((th - aTRT) / bTRT, 2.0));
            spec = vec3(0.35) * mR + HAIR * 1.6 * mTRT;
        }
        col = (0.2 * diffuse + spec) * lit * gap + 0.02 * HAIR;
    }
    col = pow(tone(2.0 * col), vec3(1.0 / 2.2));
    if (abs(gl_FragCoord.x - 0.5 * resolution.x) < 1.0) col = vec3(1.0);
    fragColor = vec4(col, 1.0);
}
