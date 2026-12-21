#version 440
// Same 1600 x 1000 coordinate system and gradients as brand/render_wallpapers.py.
// Bake with qsb --glsl '300 es,150,330' --qsbversion 65 -o orbit.frag.qsb orbit.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float night;
    float lockProgress;
    float ambient;
    vec2 pointer;
    vec2 viewport;
    float framing;
    float wave;
    vec2 contact;
};

vec4 col(uint d, uint n, float k) {
    vec4 cd = vec4(uvec4((d >> 24u) & 255u, (d >> 16u) & 255u, (d >> 8u) & 255u, d & 255u));
    vec4 cn = vec4(uvec4((n >> 24u) & 255u, (n >> 16u) & 255u, (n >> 8u) & 255u, n & 255u));
    return mix(cd, cn, k) / 255.0;
}

vec2 rot(vec2 v, float deg) {
    float a = radians(deg), c = cos(a), s = sin(a);
    return vec2(v.x * c - v.y * s, v.x * s + v.y * c);
}

float edist(vec2 p, vec2 c, vec2 r, float deg) {
    vec2 d = p - c;
    float a = radians(deg), ca = cos(a), sa = sin(a);
    return length(vec2(d.x * ca + d.y * sa, d.y * ca - d.x * sa) / r);
}

vec4 g2(float t, uint d0, uint n0, uint d1, uint n1, float k) {
    return mix(col(d0, n0, k), col(d1, n1, k), clamp(t, 0.0, 1.0));
}

vec4 g3(float t, float o1, uint d0, uint n0, uint d1, uint n1, uint d2, uint n2, float k) {
    vec4 c = col(d0, n0, k);
    c = mix(c, col(d1, n1, k), clamp(t / o1, 0.0, 1.0));
    return mix(c, col(d2, n2, k), clamp((t - o1) / (1.0 - o1), 0.0, 1.0));
}

vec4 g4(float t, vec2 o, uint d0, uint n0, uint d1, uint n1, uint d2, uint n2, uint d3, uint n3, float k) {
    vec4 c = col(d0, n0, k);
    c = mix(c, col(d1, n1, k), clamp(t / o.x, 0.0, 1.0));
    c = mix(c, col(d2, n2, k), clamp((t - o.x) / (o.y - o.x), 0.0, 1.0));
    return mix(c, col(d3, n3, k), clamp((t - o.y) / (1.0 - o.y), 0.0, 1.0));
}

vec4 g5(float t, vec3 o, uint d0, uint n0, uint d1, uint n1, uint d2, uint n2, uint d3, uint n3, uint d4, uint n4, float k) {
    vec4 c = col(d0, n0, k);
    c = mix(c, col(d1, n1, k), clamp(t / o.x, 0.0, 1.0));
    c = mix(c, col(d2, n2, k), clamp((t - o.x) / (o.y - o.x), 0.0, 1.0));
    c = mix(c, col(d3, n3, k), clamp((t - o.y) / (o.z - o.y), 0.0, 1.0));
    return mix(c, col(d4, n4, k), clamp((t - o.z) / (1.0 - o.z), 0.0, 1.0));
}

vec4 g6(float t, vec4 o, uint d0, uint n0, uint d1, uint n1, uint d2, uint n2, uint d3, uint n3, uint d4, uint n4, uint d5, uint n5, float k) {
    vec4 c = col(d0, n0, k);
    c = mix(c, col(d1, n1, k), clamp(t / o.x, 0.0, 1.0));
    c = mix(c, col(d2, n2, k), clamp((t - o.x) / (o.y - o.x), 0.0, 1.0));
    c = mix(c, col(d3, n3, k), clamp((t - o.y) / (o.z - o.y), 0.0, 1.0));
    c = mix(c, col(d4, n4, k), clamp((t - o.z) / (o.w - o.z), 0.0, 1.0));
    return mix(c, col(d5, n5, k), clamp((t - o.w) / (1.0 - o.w), 0.0, 1.0));
}

void over(inout vec3 rgb, vec4 s, float cov, float gain) {
    rgb = mix(rgb, s.rgb * gain, cov * s.a);
}

void main() {
    // Centered cover mapping from viewport to 1600x1000 viewBox
    vec2 vp = max(viewport, vec2(1.0));
    float sc = max(vp.x / 1600.0, vp.y / 1000.0);
    vec2 p = vec2(800.0, 500.0) + (qt_TexCoord0 - 0.5) * (vp / sc);

    // Three continuous poses. Subtracting the eased ambient phase keeps
    // the lock pose out of a direct desktop ↔ AOD trip, even in reverse.
    float l = clamp(lockProgress, 0.0, 1.0);
    float a = clamp(ambient, 0.0, l);
    float lp = smoothstep(0.0, 1.0, l);
    float amb = smoothstep(0.0, 1.0, a);
    float open = lp - amb;
    float k = mix(clamp(night, 0.0, 1.0), 1.0, amb);
    vec2 par = clamp(pointer, -1.0, 1.0) * mix(0.55, 1.0, lp) * (1.0 - amb);
    float travel = 4.0 * lp * (1.0 - lp);
    float eclipse = 4.0 * amb * (1.0 - amb);
    float fit = mix(1.0, clamp(framing, 0.25, 1.0), lp);
    p = vec2(800.0, 500.0) + (p - vec2(800.0, 500.0)) / fit;
    sc *= fit;
    float crest = 0.0;
    if (wave > 0.0 && wave < 1.0 && amb < 1.0) {
        vec2 delta = (qt_TexCoord0 - contact) * (vp / sc);
        float dist = length(delta);
        float offset = (dist - 1150.0 * wave) / (70.0 + 140.0 * wave);
        float power = smoothstep(0.0, 0.12, wave) * (1.0 - smoothstep(0.22, 1.0, wave));
        crest = exp2(-1.5 * offset * offset) * power * (1.0 - amb);
        p += delta / max(dist, 1.0) * (13.0 * offset * crest);
    }
    vec2 dSky = -par * vec2(18.0, 12.0);

    // The sun clears the horizon first. The near edge of the ring follows
    // a lower arc, then turns edge-on as the eclipse closes.
    vec2 dSun = vec2(67.0, -194.0) * open + vec2(67.0, -55.0) * amb
              - vec2(53.0, 55.0) * travel + par * vec2(19.0, 13.0);
    float sunScale = 1.0 - 0.025 * open - 0.37 * amb;
    vec2 sunC = vec2(733.0, 706.0) + dSun;
    float sunR = 222.0 * sunScale;

    float turn = smoothstep(0.07, 1.0, l);
    vec2 dOrbit = vec2(-708.0, 92.0) * turn + vec2(0.0, 138.0) * amb
                + vec2(0.0, 136.0) * travel + par * vec2(46.0, 28.0);
    float dAng = 12.0 * open + 44.0 * amb + 23.0 * travel + 3.0 * eclipse
               + par.x * (1.8 + 5.0 * open) - par.y * 3.0 * open;
    float outA = -34.0 + dAng;
    vec2 outC = vec2(1508.0, 421.0) + dOrbit;
    vec2 outR = vec2(805.0, 564.0) - vec2(104.0, 394.0) * lp - vec2(224.0, 63.0) * amb;
    vec2 inR = vec2(420.0, 227.0) + vec2(137.0, -147.0) * lp - vec2(133.0, -2.0) * amb;
    float orbScale = outR.x / 805.0;
    vec2 inC = outC + rot(vec2(-23.0, 29.0), dAng) * (1.0 - lp);
    vec2 dBlue = vec2(258.0, 247.0) * lp + vec2(413.0, 84.0) * amb
               + vec2(-98.0, 21.0) * travel + par * vec2(68.0, 42.0);
    vec2 blueC = vec2(-75.0, 2078.0) + dBlue;

    vec3 rgb = vec3(0.0);

    // Sky
    float skyGain = 1.0 - 0.96 * amb;
    over(rgb, g3(edist(p, vec2(290.0, 214.0) + dSky, vec2(1410.0, 950.0), 15.0), 0.55,
        0xefeadaffu, 0x22272affu, 0xe1dfcaffu, 0x171c21ffu, 0xc4c6aeffu, 0x0c1017ffu, k), 1.0, skyGain);
    over(rgb, g2(edist(p, vec2(1320.0, 630.0) + dSky + dOrbit * 0.35, vec2(760.0, 500.0), -34.0 + 0.5 * dAng),
        0xefe5ccffu, 0x27303cffu, 0xcfc8ac00u, 0x10141c00u, k), 1.0, skyGain);
    over(rgb, g3(edist(p, sunC, vec2(491.0, 420.0) * sunScale, 0.0), 0.6,
        0xffae59dbu, 0xf2632da8u, 0xffa75947u, 0xf7683024u, 0xffa75900u, 0xf7683000u, k), 1.0, 1.0 - 0.45 * amb);

    // Sun
    float dSunE = length(p - sunC) / sunR;
    float covSun = clamp(0.5 - (dSunE - 1.0) * sunR * sc, 0.0, 1.0);
    if (covSun > 0.0) {
        over(rgb, g5(edist(p, sunC + vec2(57.0, -162.0) * sunScale, vec2(340.0, 339.0) * sunScale, 0.0), vec3(0.26, 0.58, 0.82),
            0xff3707ffu, 0xff410dffu, 0xff500bffu, 0xff6615ffu, 0xff9614ffu, 0xff9e26ffu,
            0xffd266ffu, 0xffcb68ffu, 0xffbb64ffu, 0xe4661cffu, k), covSun, 1.0 - 0.40 * amb);
        over(rgb, g4(dSunE, vec2(0.87, 0.98),
            0xfff1b900u, 0xff642600u, 0xffeed000u, 0xff692500u,
            0xffe4b551u, 0xff872d38u, 0xfff7e2b0u, 0xffb44285u, k), covSun, 1.0 - 0.25 * amb);
    }

    // Orbit ring (outer ellipse minus inner ellipse)
    float dOut = edist(p, outC, outR, outA);
    float dIn  = edist(p, inC, inR, outA);
    float covOrbit = clamp(0.5 - (dOut - 1.0) * min(outR.x, outR.y) * sc, 0.0, 1.0)
                   * clamp(0.5 + (dIn - 1.0) * min(inR.x, inR.y) * sc, 0.0, 1.0);
    // A band tilted through the equator. The upper half disappears behind
    // the sun while the lower, lit face passes in front of it.
    vec2 local = rot(p - outC, -outA);
    float outside = (dOut - 1.0) * outR.y;
    float inside = (dIn - 1.0) * inR.y;
    float farSide = 1.0 - smoothstep(-0.8 * inR.y, 0.8 * inR.y, local.y);
    float depth = smoothstep(0.20, 0.75, lp);
    covOrbit *= 1.0 - farSide * covSun * depth;
    float rim = min(abs(outside), abs(inside));
    float beam = exp2(-abs(local.x / outR.x + 0.54 - 0.52 * par.x - 1.30 * travel - 0.7 * eclipse) * 3.8);
    float annulus = smoothstep(0.06, 0.84, lp);
    float along = local.x / outR.x;
    float warmth = exp2(-abs(along + 0.035 * par.x) * 2.9) * (1.0 - 0.84 * farSide);
    // A shadow from the near edge picks up the same tilt as the band.
    float penumbra = exp2(-abs(inside + 13.0) * 0.023) * covSun * (1.0 - farSide);
    rgb *= 1.0 - annulus * penumbra * vec3(0.09, 0.34, 0.51);
    if (covOrbit > 0.0) {
        float orbGain = 1.0 - 0.78 * amb;
        over(rgb, g6(dOut, vec4(0.49, 0.68, 0.88, 0.98),
            0xc5b292ffu, 0x101216ffu, 0xffeddaffu, 0x373335ffu, 0xe6d4bcffu, 0x242427ffu,
            0xf6ecdaffu, 0x323338ffu, 0xfff9edffu, 0x414247ffu, 0xfffdf6ffu, 0x515156ffu, k), covOrbit, orbGain);
        over(rgb, g2(edist(p, outC + rot(vec2(-73.0, 444.0), dAng) * orbScale, vec2(600.0, 326.0) * orbScale, -21.0 + dAng),
            0xfff9efccu, 0x5b48415eu, 0xfff5dd00u, 0x4e3b3700u, k), covOrbit, orbGain);
        over(rgb, g4(edist(p, vec2(749.0, 748.0) + mix(dOrbit, dSun, 0.65), vec2(415.0, 524.0) * sunScale, -22.0 + 0.5 * dAng), vec2(0.28, 0.63),
            0xff8310ffu, 0xff6b0affu, 0xffb44fc8u, 0xff721798u,
            0xffc45b40u, 0xf769252fu, 0xffd97e00u, 0xff721700u, k), covOrbit, 1.0 - 0.45 * amb);
        over(rgb, g2(edist(p, vec2(978.0, 991.0) + mix(dOrbit, dBlue, 0.5), vec2(310.0, 96.0) * orbScale, 44.0 + 0.5 * dAng),
            0x6534198cu, 0x090908d4u, 0x61321e00u, 0x09090b00u, k), covOrbit, orbGain);
        if (annulus > 0.0) {
            float t = clamp(inside / max(0.01, inside - outside), 0.0, 1.0);
            float heat = min(1.0, warmth * 1.22 + 0.35 * covSun);
            vec3 ice = mix(vec3(0.74, 0.82, 0.89), vec3(0.10, 0.19, 0.30), k);
            vec3 gold = mix(vec3(1.0, 0.53, 0.17), vec3(1.0, 0.32, 0.055), k);
            vec3 metal = mix(ice, gold, heat);
            float fresnel = exp2(-abs(t - 0.82) * 8.0);
            float light = 0.4 + 0.32 * t + beam * 0.39 + 0.33 * exp2(-inside * 0.09);
            vec3 pearl = mix(vec3(0.83, 0.86, 0.94), vec3(1.0, 0.68, 0.35), warmth);
            vec3 face = mix(metal * light, pearl, 0.50 * exp2(-abs(t - 0.11) * 7.0));
            face += (0.1 + 0.36 * beam) * pearl * exp2(-rim * 0.22);
            face += 0.21 * fresnel * (beam + heat) * pearl;
            face += 0.19 * pearl * (0.33 + beam) * exp2(-abs(t - 0.83) * 70.0);
            face += 0.48 * vec3(1.0, 0.53, 0.19) * exp2(-inside * 0.055) * heat;
            face *= 1.0 - 0.34 * k * farSide;
            rgb = mix(rgb, face, covOrbit * annulus);
        }
    }

    // Blue foreground sphere
    float dBlueE = length(p - blueC) / 1565.0;
    float covBlue = clamp(0.5 - (dBlueE - 1.0) * 1565.0 * sc, 0.0, 1.0);
    if (covBlue > 0.0) {
        over(rgb, g6(dBlueE, vec4(0.52, 0.82, 0.95, 0.993),
            0x28445affu, 0x0b131effu, 0x507999ffu, 0x102136ffu, 0x7faacaffu, 0x203951ffu,
            0x9fbed2ffu, 0x335571ffu, 0xb8d4e3ffu, 0x517691ffu, 0xd8e6eaffu, 0x6991a9ffu, k), covBlue, 1.0 - 0.86 * amb);
        over(rgb, g4(edist(p, vec2(724.0, 718.0) + vec2(mix(dBlue.x, dSun.x, 0.7) - 190.0 * open, dBlue.y - 102.0 * lp), vec2(412.0, 132.0) * sunScale, 27.0 - 11.0 * lp), vec2(0.32, 0.73),
            0xffa138ffu, 0xff761affu, 0xffb579c3u, 0xe56731ceu,
            0xffceb448u, 0xf5662327u, 0xffe4d900u, 0xff824400u, k), covBlue, 1.0 - 0.48 * amb);
        over(rgb, g2(edist(p, vec2(418.0, 671.0) + dBlue, vec2(524.0, 185.0), 18.0),
            0xfff8ef4cu, 0xbcc7ef22u, 0xfff7ed00u, 0xbbc7ee00u, k), covBlue, 1.0 - 0.55 * amb);
    }

    if (crest > 0.0) {
        float rimLight = exp2(-rim * 0.052)
            + exp2(-abs(dSunE - 1.0) * 16.0) + exp2(-abs(dBlueE - 1.0) * 70.0);
        rgb += vec3(1.0, 0.77, 0.54) * crest * (0.045 + rimLight * 0.25);
    }
    if (lp > 0.0) {
        // A glint runs along the sun and then the two edges of the band.
        vec2 n = (p - sunC) / sunR;
        float s = (dSunE - 1.0) * sunR;
        float exposed = (1.0 - covBlue) * (1.0 - covOrbit);
        vec2 lightDir = rot(vec2(1.0, 0.0), -225.0 + 179.0 * lp + 20.0 * par.x);
        float glint = exp2(-6.0 * length(n - lightDir));
        vec3 warm = vec3(1.0, 0.58, 0.18);
        vec3 cold = vec3(0.36, 0.64, 1.0);
        float sunLight = exp2(-abs(s) * 0.42) + 0.26 * exp2(-abs(s) * 0.037);
        float spec = exp2(-rim * 0.78) + 0.15 * exp2(-rim * 0.091);
        float visibleArc = (1.0 - covBlue) * (1.0 - farSide * covSun * depth);
        rgb += lp * warm * exposed * (0.36 + 1.65 * glint) * sunLight;
        rgb += annulus * visibleArc * (0.08 + 0.4 * beam) * mix(cold, warm, covSun) * spec;

        if (amb > 0.0) {
            vec2 moon = n - vec2(0.68, -0.74) * (2.3 - 2.215 * smoothstep(0.0, 0.93, a));
            float limb = (length(moon) - 1.0) * sunR;
            float daylight = smoothstep(-1.7, 1.7, limb);
            float glow = smoothstep(-0.7, 0.9, dot(n, vec2(-0.73, 0.69)));
            vec3 crescent = mix(vec3(0.75, 0.19, 0.03), vec3(1.0, 0.70, 0.27), glow);
            vec3 dusk = crescent * covSun * daylight * (0.1 + 0.7 * glow);
            dusk += warm * (0.03 + 0.29 * glow) * sunLight;
            dusk *= exposed;
            dusk += warm * exp2(-abs(s) * 0.045) * (0.14 + 0.46 * glow) * 0.3;
            dusk += mix(cold, warm, exp2(-abs(s) * 0.011)) * visibleArc
                * (0.31 * spec + 0.075 * covOrbit) * (0.26 + beam + warmth);
            rgb = mix(rgb * (1.0 - 0.9 * covSun * (1.0 - daylight) * exposed), dusk, amb);
        }
    }

    // Shared sub-LSB dither to suppress 8-bit contour rings without chroma noise
    float dither = (fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0;
    fragColor = vec4(clamp(rgb + dither, 0.0, 1.0), 1.0) * qt_Opacity;
}
