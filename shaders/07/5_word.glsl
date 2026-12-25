#version 150
uniform float time;
uniform vec2 resolution;
out vec4 fragColor;

float segment(vec2 p, vec2 a, vec2 b) {
    vec2 u = b - a;
    float t = clamp(dot(p - a, u) / dot(u, u), 0.0, 1.0);
    return length(p - a - t * u);
}
float cbrt(float x) { return sign(x) * pow(abs(x), 1.0 / 3.0); }

// the parameter t in [0, 1] of the point of the curve A, B, C nearest to p
float nearest(vec2 p, vec2 A, vec2 B, vec2 C) {
    vec2 a = B - A, b = A - 2.0 * B + C, d = A - p;
    float bb = dot(b, b);
    if (bb < 1e-8) {                         // a straight piece: chapter 3
        vec2 u = C - A;
        return clamp(dot(p - A, u) / dot(u, u), 0.0, 1.0);
    }
    // (b.b) t^3 + 3 (a.b) t^2 + (2 a.a + d.b) t + d.a = 0, divided by b.b
    float k2 = 3.0 * dot(a, b) / bb;
    float k1 = (2.0 * dot(a, a) + dot(d, b)) / bb;
    float k0 = dot(d, a) / bb;
    // t = u - k2 / 3 removes the square: u^3 + P u + Q = 0
    float P = k1 - k2 * k2 / 3.0;
    float Q = 2.0 * k2 * k2 * k2 / 27.0 - k2 * k1 / 3.0 + k0;
    float h = Q * Q / 4.0 + P * P * P / 27.0;
    if (h >= 0.0) {                          // one real root: Cardano
        float s = sqrt(h);
        float u = cbrt(-0.5 * Q + s) + cbrt(-0.5 * Q - s);
        return clamp(u - k2 / 3.0, 0.0, 1.0);
    }
    // three real roots: Viete's cosines. Keep the best of them.
    float r = sqrt(-P / 3.0);
    float phi = atan(sqrt(-h), -0.5 * Q);    // the same angle as with acos, quicker to compile
    float best = 0.0, dmin = 1e9;
    for (int k = 0; k < 3; k++) {
        float t = clamp(2.0 * r * cos((phi + 6.2831853 * float(k)) / 3.0) - k2 / 3.0, 0.0, 1.0);
        vec2 q = A + 2.0 * t * a + t * t * b;
        float dq = dot(q - p, q - p);
        if (dq < dmin) { dmin = dq; best = t; }
    }
    return best;
}
vec2 bez(vec2 A, vec2 B, vec2 C, float t) { return mix(mix(A, B, t), mix(B, C, t), t); }
float bezier(vec2 p, vec2 A, vec2 B, vec2 C) { return length(p - bez(A, B, C, nearest(p, A, B, C))); }

// how many times the ray from p to the right crosses the piece A, B, C (0, 1 or 2)
int crossings(vec2 p, vec2 A, vec2 B, vec2 C) {
    vec2 a = B - A, b = A - 2.0 * B + C;
    // y(t) = p.y:  b.y t^2 + 2 a.y t + (A.y - p.y) = 0
    float ts[2]; int n = 0;
    if (abs(b.y) < 1e-6) {                   // y is linear in t
        if (abs(a.y) > 1e-9) { ts[0] = (p.y - A.y) / (2.0 * a.y); n = 1; }
    } else {
        float disc = a.y * a.y - b.y * (A.y - p.y);
        if (disc >= 0.0) {
            float s = sqrt(disc);
            ts[0] = (-a.y - s) / b.y; ts[1] = (-a.y + s) / b.y; n = 2;
        }
    }
    int count = 0;
    for (int i = 0; i < 2; i++) {
        if (i >= n) break;
        float t = ts[i];                     // [0, 1): a shared end counts once
        if (t >= 0.0 && t < 1.0 && A.x + 2.0 * t * a.x + t * t * b.x > p.x) count++;
    }
    return count;
}

// "Paint", in TeX Gyre Pagella, the typeface of this book, in font units (1000 per em).
// Each contour lists on-curve and control points in turn; the last piece closes it.
const int NPT = 342;
const vec2 PT[NPT] = vec2[NPT](
    vec2(22,-3), vec2(95.5,0), vec2(168,0), vec2(241.5,0), vec2(315,-3), vec2(315,12),
    vec2(315,27), vec2(291,28.5), vec2(267,30), vec2(244,31.5), vec2(233.2,37.4), vec2(222.3,43.3),
    vec2(219.2,61.9), vec2(216,80.5), vec2(216,120), vec2(216,381), vec2(216,642), vec2(242.2,648),
    vec2(265.4,651), vec2(288.5,654), vec2(314,654), vec2(395,654), vec2(437.5,617.1), vec2(480,580.2),
    vec2(480,509), vec2(480,441.5), vec2(438.6,398.8), vec2(397.2,356), vec2(332,356), vec2(316.2,356),
    vec2(302.9,358), vec2(289.5,360), vec2(270,366), vec2(275,348), vec2(280,330), vec2(298,326.2),
    vec2(310.5,325.1), vec2(323,324), vec2(338,324), vec2(406.5,324), vec2(461.3,352.2), vec2(516.1,380.5),
    vec2(548,428.8), vec2(580,477), vec2(580,537), vec2(580,609), vec2(525.1,650.5), vec2(470.2,692),
    vec2(375,692), vec2(332.2,692), vec2(290,690.5), vec2(247.8,689), vec2(205,689), vec2(114.5,689),
    vec2(23,692), vec2(23,677), vec2(23,662), vec2(45.5,660.5), vec2(68,659), vec2(90.5,657.5),
    vec2(101.9,650.5), vec2(113.2,643.6), vec2(117.1,624.8), vec2(121,606), vec2(121,569), vec2(121,344.5),
    vec2(121,120), vec2(121,80.5), vec2(117.8,61.9), vec2(114.7,43.3), vec2(103.8,37.4), vec2(93,31.5),
    vec2(70,30), vec2(46,28.5), vec2(22,27), vec2(22,12), vec2(636,111), vec2(636,52.5),
    vec2(669.4,20.2), vec2(702.8,-12), vec2(762,-12), vec2(775.5,-12), vec2(787.1,-9.9), vec2(798.8,-7.8),
    vec2(804,-4), vec2(866,39), vec2(928,82), vec2(925.5,39.5), vec2(923,-3), vec2(962,0),
    vec2(1001,0), vec2(1037.5,0), vec2(1075,-3), vec2(1075,12), vec2(1075,27), vec2(1055.5,28),
    vec2(1036,29), vec2(1018,29.8), vec2(1013,40), vec2(1008,50.2), vec2(1008,87), vec2(1008,178.5),
    vec2(1008,270), vec2(1008,379.5), vec2(972.5,424.2), vec2(937,469), vec2(850,469), vec2(785.2,469),
    vec2(729,435), vec2(702.5,419), vec2(676,403), vec2(676,370.5), vec2(676,338), vec2(689,334.5),
    vec2(702,331), vec2(708.5,346.5), vec2(715,362), vec2(725,385.5), vec2(733.8,397), vec2(742.7,408.6),
    vec2(755.8,412.3), vec2(769,416), vec2(792,416), vec2(862.5,416), vec2(894.1,386.1), vec2(925.8,356.2),
    vec2(928,288), vec2(878.5,279), vec2(829,270), vec2(727,251.2), vec2(681.5,213.8), vec2(636,176.2),
    vec2(722,125), vec2(722,152.8), vec2(735.8,177.2), vec2(749.5,201.8), vec2(772,216), vec2(790.8,227.2),
    vec2(830.9,237.5), vec2(871,247.8), vec2(928,256), vec2(928,190), vec2(928,124), vec2(913.5,103.5),
    vec2(890.1,85.5), vec2(866.7,67.4), vec2(841.6,56.2), vec2(816.5,45), vec2(797,45), vec2(767,45),
    vec2(744.5,68.9), vec2(722,92.8), vec2(1125,-3), vec2(1188,0), vec2(1250,0), vec2(1312,0),
    vec2(1375,-3), vec2(1375,12), vec2(1375,27), vec2(1352,28.5), vec2(1329,30), vec2(1312,31),
    vec2(1304.2,35.8), vec2(1296.3,40.6), vec2(1294.2,55.5), vec2(1292,70.5), vec2(1292,102), vec2(1292,283.5),
    vec2(1292,465), vec2(1287.5,467), vec2(1283,469), vec2(1204.8,436.8), vec2(1127,428), vec2(1127,414),
    vec2(1127,400), vec2(1145.5,400), vec2(1164,400), vec2(1184,400), vec2(1193.3,395.5), vec2(1202.7,391),
    vec2(1205.3,375.5), vec2(1208,360), vec2(1208,327), vec2(1208,214.5), vec2(1208,102), vec2(1208,70.5),
    vec2(1205.8,55.5), vec2(1203.7,40.6), vec2(1195.8,35.8), vec2(1188,31), vec2(1171,30), vec2(1148,28.5),
    vec2(1125,27), vec2(1125,12), vec2(1200,592), vec2(1200,569.5), vec2(1213.8,555.8), vec2(1227.5,542),
    vec2(1250,542), vec2(1272.5,542), vec2(1286.2,555.8), vec2(1300,569.5), vec2(1300,592), vec2(1300,613.8),
    vec2(1286.4,627.9), vec2(1272.8,642), vec2(1251,642), vec2(1227.8,642), vec2(1213.9,628.2), vec2(1200,614.5),
    vec2(1397,-3), vec2(1458.5,0), vec2(1521,0), vec2(1583.5,0), vec2(1645,-3), vec2(1645,12),
    vec2(1645,27), vec2(1622.5,28.5), vec2(1600,30), vec2(1583,31), vec2(1575.2,35.8), vec2(1567.3,40.6),
    vec2(1565.2,55.5), vec2(1563,70.5), vec2(1563,102), vec2(1563,208), vec2(1563,314), vec2(1563,336.5),
    vec2(1582,358.1), vec2(1601.1,379.8), vec2(1630.3,393.9), vec2(1659.5,408), vec2(1690,408), vec2(1740.2,408),
    vec2(1770.6,373.4), vec2(1801,338.8), vec2(1801,281), vec2(1801,139), vec2(1801,-3), vec2(1840,0),
    vec2(1880,0), vec2(1921,0), vec2(1963,-3), vec2(1963,12), vec2(1963,27), vec2(1942.5,28.5),
    vec2(1922,30), vec2(1905,31), vec2(1897.2,35.6), vec2(1889.3,40.2), vec2(1887.2,55.1), vec2(1885,70),
    vec2(1885,102), vec2(1885,198.5), vec2(1885,295), vec2(1885,469), vec2(1718,469), vec2(1690.2,469),
    vec2(1672.5,463.2), vec2(1654.8,457.5), vec2(1639,444), vec2(1601,411), vec2(1563,378), vec2(1563,421.5),
    vec2(1563,465), vec2(1558.5,467), vec2(1554,469), vec2(1475.8,436.8), vec2(1398,428), vec2(1398,414),
    vec2(1398,400), vec2(1416.5,400), vec2(1435,400), vec2(1455,400), vec2(1464.3,395.5), vec2(1473.7,391),
    vec2(1476.3,375.5), vec2(1479,360), vec2(1479,327), vec2(1479,214.5), vec2(1479,102), vec2(1479,70.5),
    vec2(1476.8,55.5), vec2(1474.7,40.6), vec2(1466.8,35.8), vec2(1459,31), vec2(1442,30), vec2(1419.5,28.5),
    vec2(1397,27), vec2(1397,12), vec2(1995,378), vec2(2033,380), vec2(2071,382), vec2(2071,238),
    vec2(2071,94), vec2(2071,38.5), vec2(2097.1,13.2), vec2(2123.2,-12), vec2(2181,-12), vec2(2198.2,-12),
    vec2(2213.9,-8.6), vec2(2229.5,-5.2), vec2(2234,0), vec2(2258,26.5), vec2(2282,53), vec2(2275.5,61.5),
    vec2(2269,70), vec2(2235.1,51), vec2(2210,51), vec2(2180.8,51), vec2(2167.9,67.1), vec2(2155,83.2),
    vec2(2155,120), vec2(2155,251), vec2(2155,382), vec2(2219,382), vec2(2283,382), vec2(2287.5,409),
    vec2(2292,436), vec2(2223.5,433), vec2(2155,430), vec2(2155,449), vec2(2155,468), vec2(2155,499.5),
    vec2(2157.5,530.8), vec2(2160,562), vec2(2166,610), vec2(2160,615.5), vec2(2154,621), vec2(2136,609.8),
    vec2(2114.1,600.1), vec2(2092.2,590.5), vec2(2069,583), vec2(2071.2,560.5), vec2(2072.1,543.5), vec2(2073,526.5),
    vec2(2073,504), vec2(2073,469), vec2(2073,434), vec2(2034,416.5), vec2(1995,399), vec2(1995,388.5));
const int NC = 7;
const int CONTOUR[NC + 1] = int[NC + 1](0, 76, 132, 152, 194, 210, 290, 342);
const int NL = 5;
const int LETTER[NL + 1] = int[NL + 1](0, 1, 3, 5, 6, 7);
const vec4 BOX[NL] = vec4[NL](
    vec4(22, -3, 580, 692),
    vec4(636, -12, 1075, 469),
    vec4(1125, -3, 1375, 642),
    vec4(1397, -3, 1963, 469),
    vec4(1995, -12, 2292, 621));

float sdWord(vec2 p) {                       // p in font units; negative inside the letters
    float d = 1e9;
    int count = 0;
    // always NL. But a compiler that knows the number copies the loop out NL times, which can take a minute
    int letters = time < -1.0 ? 0 : NL;
    for (int l = 0; l < letters; l++) {
        vec4 box = BOX[l];
        vec2 q = max(max(box.xy - p, p - box.zw), 0.0);   // distance to the box, chapter 3
        bool near = length(q) < d;
        bool ray = p.y >= box.y && p.y <= box.w && p.x <= box.z;
        if (!near && !ray) continue;         // this letter can't matter
        for (int c = LETTER[l]; c < LETTER[l + 1]; c++) {
            int s = CONTOUR[c], e = CONTOUR[c + 1];
            for (int i = s; i < e; i += 2) {
                vec2 A = PT[i], B = PT[i + 1], C = PT[i + 2 < e ? i + 2 : s];
                if (near) d = min(d, bezier(p, A, B, C));
                if (ray) count += crossings(p, A, B, C);
            }
        }
    }
    return (count % 2 == 1) ? -d : d;
}

void main(void) {
    vec2 p = (2.0 * gl_FragCoord.xy - resolution) / resolution.y;
    // zoom from the whole word to 256 times, and back, toward the corner of the P's foot
    float zoom = exp2(8.0 * (0.5 - 0.5 * cos(0.25 * time)));
    vec2 target = vec2(22.0, -3.0);         // the first point of the outline
    vec2 f = mix(vec2(1150.0, 330.0), target, 1.0 - 1.0 / zoom) + p * 1300.0 / zoom;
    float px = 2.0 / resolution.y * 1300.0 / zoom;     // one pixel, in font units

    float sd = sdWord(f);
    float shadow = sdWord(f - vec2(18.0, -18.0));
    vec3 col = vec3(0.96, 0.94, 0.9);                                  // paper
    col *= 1.0 - 0.25 * (1.0 - smoothstep(-px, 40.0, shadow));          // a soft shadow
    col = mix(col, vec3(0.75, 0.5, 0.15), 1.0 - smoothstep(-px, px, abs(sd + 6.0) - 6.0));  // gold rim
    col = mix(col, vec3(0.08, 0.1, 0.2), 1.0 - smoothstep(-px, px, sd + 12.0));            // ink
    fragColor = vec4(pow(col, vec3(1.0 / 2.2)), 1.0);
}
