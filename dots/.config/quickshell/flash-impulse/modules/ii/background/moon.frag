#version 440
// Bake with qsb --glsl '300 es,150,330' --qsbversion 65 -o moon.frag.qsb moon.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float night;
    float moonZoom;
    float ambient;
    float altitude;
    float distant;
    vec2 pointer;
    vec2 viewport;
    float softness;
    float siteSpan;
    float siteMix;
    float wave;
    vec2 contact;
    vec3 siteEast;
    vec3 siteSouth;
    vec3 siteCenter;
};
layout(binding = 1) uniform sampler2D globe;
layout(binding = 2) uniform sampler2D terrain;
layout(binding = 3) uniform sampler2D previous;

vec2 rotate2(vec2 p, float a) {
    float c = cos(a), s = sin(a);
    return vec2(c*p.x-s*p.y, s*p.x+c*p.y);
}

float hash(vec2 p) {
    vec3 q = fract(p.xyx * vec3(0.1231, 0.1327, 0.0973));
    q += dot(q, q.yzx + 19.19);
    return fract((q.x + q.y) * q.z);
}

vec3 space(vec2 p, float view, float farWeight) {
    vec2 grid = (p + vec2(-.015, .022)*view) * 26.0;
    vec2 cell = floor(grid);
    float seed = hash(cell);
    vec2 d = fract(grid) - (vec2(hash(cell + 8.), hash(cell - 41.)) * .76 + .12);
    float point = exp2(-1360.0 * dot(d, d)) * smoothstep(.36, .99, seed);
    float dust = exp2(-6.0 * abs(p.y + .52*p.x + .31));
    return (vec3(.009, .016, .032) + vec3(.012,.023,.044)*dust +
        vec3(.57,.72,.94) * point * .63) * (1.0 - .89*farWeight);
}

void main() {
    vec2 size = max(viewport, vec2(1.0));
    float aspect = size.x / size.y;
    float l = clamp(altitude, 0., 1.);
    float zoom = mix(moonZoom, 1.07, l);
    vec2 p = (qt_TexCoord0 - .5) * vec2(aspect, 1.) / zoom;
    float a = clamp(distant, 0., l);
    float desk = 1. - l;
    float lock = l - a;
    float transit = 4. * (l*desk + a*lock);
    float cover = max(aspect / 1.60, 1.0);
    float fit = min(aspect, 1.);
    vec2 par = pointer * (1. - a);

    // Camera range changes exponentially. Offset the optical axis on
    // approach so we cross the limb, then drift over the selected site.
    float landing = max(1.42 * pow(cover, .72) * (0.94 / siteSpan), .59 * length(vec2(aspect, 1.)));
    float radius = exp(log(landing)*desk + log(.86 * mix(.86, 1., fit))*lock
                      + log(.196 * fit)*a);
    vec2 center = vec2(.46 * fit, .574) * lock + vec2(0., .159) * a
                + vec2(.13, -.09) * transit + vec2(.014, .010)*par;
    vec2 plane = (p - center) / radius;
    float len = length(plane);
    float sd = (len - 1.) * radius;
    float mask = clamp(.5 - sd * size.y * zoom, 0., 1.);
    // AOD is always a night sky. In the light palette dawn follows the
    // rising horizon, keeping dark desktop text legible against the regolith.
    float day = (1. - night) * (1. - smoothstep(.19, .66, ambient));
    vec3 rgb = mask < 1. && day < 1. ? space(p, l+a, a) : vec3(0.);
    float dawn = smoothstep(-.66,.24,p.y + .17*p.x);
    vec3 sky = mix(vec3(.57,.69,.80), vec3(.97,.91,.82), dawn);
    rgb = mix(rgb, sky, day);
    vec3 key = normalize(vec3(.86, -.42, .25 + .26 * lock));
    float side = max(0., dot(plane, key.xy) / max(.0001, len));
    float halo = exp2(-max(0., sd) * 21.) * side * side;
    rgb += vec3(.073, .128, .214) * halo * (1. - .88*a);

    if (mask > 0.) {
        // Exact perspective projection of the near ray/sphere hit. Local
        // axes point right, down, and towards the viewer respectively.
        float z = sqrt(max(0., 1. - dot(plane,plane)));
        float k = radius * inversesqrt(radius*radius + 6.25);
        vec3 n = vec3(plane*sqrt(1. - k*k), z+k) / (1. + k*z);
        float roll = .27*a - .11*lock + .15*transit;
        vec3 site = n;
        site.xy = rotate2(site.xy, roll);
        site.xz = rotate2(site.xz, .48*a + .18*lock + .042*transit - .013*par.x);
        site.yz = rotate2(site.yz, -.18*a - .14*lock + .088*transit - .008*par.y);
        vec2 local = site.xy / siteSpan + .5;
        float blendWeight = smoothstep(.10, .78, desk) * smoothstep(.66,.82,site.z)
                    * (1. - smoothstep(.414,.472,length(local-.5)));
        vec3 rock = vec3(0.);
        if (blendWeight < 1.) {
            vec3 pos = mat3(siteEast, siteSouth, siteCenter) * site;
            vec2 uv = vec2(atan(pos.x, pos.z) * .15915494, asin(clamp(pos.y,-1.,1.)) * .31830989) + .5;
            vec3 map = texture(globe, uv, softness * 4.).rgb;
            vec2 slope = map.gb * 2. - 1.;
            vec3 normal = normalize(n + vec3(slope.x, -slope.y, 0.) * .75);
            float incidence = dot(normal,key);
            float sun = smoothstep(-.09, .075, incidence) * sqrt(max(0.,incidence));
            float value = max(0.,map.r-.04) * (.135 + 1.34*sun);
            float rim = pow(1. - z, 2.5) * side;
            vec3 mineral = mix(vec3(.53,.68,.84),vec3(1.10,1.08,1.04),sun);
            rock = value * mineral + rim * vec3(.10,.18,.28) + vec3(.007,.012,.022);
            rock += vec3(.34,.44,.55) * side * exp2(-abs(sd)*size.y*.63);
            vec3 daytime = sqrt(rock) * vec3(.87,.86,.83) + vec3(.21,.21,.22);
            rock = mix(rock, mix(daytime, sky, .21), day);
        }
        if (blendWeight > 0.) {
            vec3 closeup = texture(terrain,local, softness * 4.).rgb;
            if (siteMix < 1.)
                closeup = mix(texture(previous,local).rgb, closeup, siteMix);
            float shade = smoothstep(-.85,.72,p.x - .62*p.y + .02*par.x);
            vec3 earthshine = closeup * vec3(.64,.70,.78) * mix(.78,1.25,shade);
            vec3 sunlit = sqrt(closeup) * .93 + vec3(.17,.175,.18);
            sunlit *= mix(vec3(1.01,1.,.97),vec3(.94,.98,1.03),shade);
            closeup = mix(earthshine + vec3(.008,.015,.028), sunlit, day);
            rock = mix(rock, closeup, blendWeight);
        }
        if (wave < 1. && a < .99) {
            float d = length((qt_TexCoord0 - contact) * vec2(aspect, 1.));
            float ring = (d - .54 * wave) / (.045 + .07 * wave);
            rock += vec3(.072,.106,.15) * exp2(-ring*ring) * sin(wave*3.14159) * (1. - a);
        }
        rgb = mix(rgb, rock * (1. - .49*a * (1. - day)), mask);
    }

    float vignette = dot(qt_TexCoord0-.5, qt_TexCoord0-.5);
    rgb *= 1. - mix(.60,.09,day) * vignette;
    float dither = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(.06711056,.00583715)))) - .5;
    fragColor = vec4(clamp(rgb + dither/255., 0., 1.),1.) * qt_Opacity;
}
