#version 440
// Bake with qsb --glsl '300 es,150,330' --qsbversion 65 -o moon.frag.qsb moon.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float night;
    float moonZoom;
    float altitude;
    float distant;
    vec4 attitude;
    vec4 illumination;
    vec3 planet;
    float focal;
    float homeDepth;
    vec4 oldAttitude;
    vec4 oldPlanet;
    vec3 oldEast;
    vec3 oldCenter;
    vec4 orbiting;
    float tile;
    vec2 pointer;
    vec2 viewport;
    float softness;
    vec4 clockArea;
    float clockShade;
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
layout(binding = 4) uniform sampler2D satellite;

vec4 craft(float i, vec2 uv) {
    vec2 cell = vec2(mod(i, 12.), floor(i / 12.));
    return texture(satellite, (cell + uv) / vec2(12., 8.));
}

vec3 turn(vec4 q, vec3 v) {
    return v + 2. * cross(q.xyz, cross(q.xyz, v) + q.w*v);
}

// Camera space looks along +Z. Undo the model rotation and the reflection
// of the source mesh, then convert to the equirectangular texture's axes.
vec3 unproject(vec4 rotation, vec3 v) {
    vec4 inverseTurn = vec4(-rotation.xyz, rotation.w);
    return turn(inverseTurn, v * vec3(1., -1., 1.)).zyx * vec3(1., -1., 1.);
}

const float HOME_FOCAL = 5.71502615;

float cover(float aspect, float depth, float span) {
    float diagonal = length(vec2(aspect, 1.));
    return max(1., 1.18 * diagonal * sqrt(depth*depth - 1.) / (span * HOME_FOCAL));
}

vec2 reframe(vec3 center, vec4 rotation, vec3 pole, float lens) {
    vec3 pivot = turn(rotation, pole.zyx * vec3(1., -1., 1.)) * vec3(1., -1., 1.);
    return lens * (center.xy + pivot.xy) / (center.z + pivot.z);
}

vec2 previousUv(vec2 p, float aspect) {
    vec3 center = oldPlanet.xyz;
    center.x *= min(1., aspect);
    float lens = HOME_FOCAL * cover(aspect, center.z, oldPlanet.w) * moonZoom;
    vec2 offset = reframe(center, oldAttitude, oldCenter, lens);
    vec3 ray = normalize(vec3(p + offset, lens));
    vec3 impact = cross(ray, center);
    float depth = dot(ray, center) - sqrt(max(0., 1. - dot(impact, impact)));
    vec3 pos = unproject(oldAttitude, ray * depth - center);
    return vec2(dot(pos, oldEast), dot(pos, cross(oldCenter, oldEast))) / oldPlanet.w + .5;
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
    float a = clamp(distant, 0., l);
    float desk = 1. - l;
    float lock = l - a;
    vec2 par = pointer * (1. - a);
    vec2 p = (qt_TexCoord0 - .5) * vec2(aspect, 1.);
    // Preserve the portrait lens throughout the pull-back, then cover
    // the full diagonal with the selected site as the lens closes.
    float fit = min(1., aspect * 1.45);
    float land = cover(aspect, homeDepth, siteSpan);
    float aperture = smoothstep(3.82, 5.715, focal);
    float lens = focal * mix((1.06 + .22*a) * fit, land * moonZoom, aperture);
    vec3 center = planet;
    center.x *= min(1., aspect);
    vec2 offset = vec2(.014, .010)*par + vec2(0., .155*a + .08*lock);

    // Reframe the portrait close-up for the monitor. Keep the chart
    // centered even where the selected crater lies off the optical axis.
    float framing = smoothstep(.76, 1., desk) * aperture;
    offset -= framing * reframe(center, attitude, siteCenter, lens);

    // Ray / unit sphere intersection. Use the perpendicular distance
    // instead of subtracting large squared distances at AOD altitude.
    vec3 ray = normalize(vec3(p - offset, lens));
    vec3 impact = cross(ray, center);
    float r2 = dot(impact, impact);
    float radius = lens * inversesqrt(max(1., center.z*center.z - 1.));
    float sd = (sqrt(r2) - 1.) * radius;
    float mask = clamp(.5 - sd * size.y, 0., 1.);
    vec3 key = turn(illumination, vec3(0., 0., 1.)) * vec3(-1., 1., 1.);
    vec2 radial = p - offset - center.xy * (lens / center.z);
    float side = max(0., dot(radial, key.xy) / max(.0001, length(radial)));

    // The UI can finish before the camera. Carry dawn through the release
    // layer on the same coordinate as the globe.
    float day = (1. - night) * (1. - smoothstep(.13, .84, a));
    vec3 rgb = mask < 1. && day < 1. ? space(p, l+a, a) : vec3(0.);
    float dawn = smoothstep(-.66,.24,p.y + .17*p.x);
    vec3 sky = mix(vec3(.57,.69,.80), vec3(.97,.91,.82), dawn);
    rgb = mix(rgb, sky, day);
    if (mask < 1.) {
        float halo = exp2(-max(0., sd) * 21.) * side * side;
        rgb += vec3(.073, .128, .214) * halo * (1. - .88*a);
    }

    if (mask > 0.) {
        float z = sqrt(max(0., 1. - r2));
        vec3 hit = ray * (dot(ray, center) - z) - center;
        vec3 pos = unproject(attitude, hit);
        vec3 site = pos * mat3(siteEast, siteSouth, siteCenter);
        vec2 local = site.xy / siteSpan + .5;
        // Resolve fine crater relief before changing exposure. Lighting
        // only crosses over once the terrain fills the frame, so neither
        // the outline of a patch nor a dark halo travels over the globe.
        float localRadius = length(local - .5);
        float coverage = smoothstep(.7, .87, site.z) * (1. - smoothstep(.365, .49, localRadius));
        float approach = smoothstep(.5, .99, desk) * smoothstep(.46, 1.62, radius * siteSpan);
        float blendWeight = approach * coverage;
        vec3 rock = vec3(0.);
        if (blendWeight < 1.) {
            vec2 uv = vec2(atan(pos.x, pos.z) * .15915494, asin(clamp(pos.y,-1.,1.)) * .31830989) + .5;
            // An implicit mip footprint crossing the longitude seam
            // would span the entire texture and draw a vertical streak.
            vec2 dx = dFdx(uv), dy = dFdy(uv);
            dx.x -= round(dx.x);
            dy.x -= round(dy.x);
            float bias = exp2(softness * 4.);
            vec3 map = textureGrad(globe, uv, dx*bias, dy*bias).rgb;
            vec2 slope = map.gb * 2. - 1.;
            vec3 east = vec3(pos.z, 0., -pos.x) / max(length(pos.xz), .0001);
            vec3 light = unproject(attitude, key * vec3(1., 1., -1.));
            vec3 normal = normalize(pos + (east*slope.x - cross(pos, east)*slope.y) * .75);
            float incidence = dot(normal, light);
            float sun = smoothstep(-.09, .075, incidence) * sqrt(max(0.,incidence));
            float value = max(0.,map.r-.04) * (.14 + 1.19*sun);
            float rim = pow(1. - z, 2.5) * side;
            vec3 mineral = mix(vec3(.53,.68,.84),vec3(1.10,1.08,1.04),sun);
            rock = value * mineral + rim * vec3(.10,.18,.28) + vec3(.007,.012,.022);
            rock += vec3(.34,.44,.55) * side * exp2(-abs(sd)*size.y*.63);
            if (day > 0.) {
                vec3 daytime = sqrt(rock) * vec3(.87,.86,.83) + vec3(.21,.21,.22);
                rock = mix(rock, mix(daytime, sky, .21), day);
            }
        }
        if (blendWeight > 0.) {
            vec3 detail = texture(terrain, local, softness * 4.).rgb;
            vec3 closeup = detail;
            if (siteMix < 1.)
                closeup = mix(texture(previous, previousUv(p - vec2(.014, .010)*par, aspect)).rgb, closeup, siteMix);
            float shade = smoothstep(-.85,.72,p.x - .62*p.y + .02*par.x);
            vec3 earthshine = closeup * vec3(.64,.70,.78) * mix(.78,1.25,shade);
            earthshine += vec3(.008,.015,.028);
            if (day > 0.) {
                vec3 sunlit = sqrt(closeup) * .93 + vec3(.17,.175,.18);
                sunlit *= mix(vec3(1.01,1.,.97),vec3(.94,.98,1.03),shade);
                closeup = mix(earthshine, sunlit, day);
            } else closeup = earthshine;
            if (blendWeight < 1. && framing < .96) {
                vec3 base = textureLod(terrain, local, 5.).rgb;
                vec3 relief = (detail - base) * .72;
                vec3 resolved = max(vec3(.0), rock + relief * (.27 + rock));
                closeup = mix(resolved, closeup, smoothstep(.16, .96, framing));
            }
            rock = mix(rock, closeup, blendWeight);
        }
        if (wave < 1. && a < .99) {
            float d = length((qt_TexCoord0 - contact) * vec2(aspect, 1.));
            float ring = (d - .54 * wave) / (.045 + .07 * wave);
            rock += vec3(.072,.106,.15) * exp2(-ring*ring) * sin(wave*3.14159) * (1. - a);
        }
        rgb = mix(rgb, rock * (1. - .49*a * (1. - day)), mask);
    }

    // Keep the clock legible while the lit limb passes behind it.
    float transit = 4. * l * desk;
    float shade = 1. - smoothstep(-.4, .2, p.y);
    rgb *= 1. - night * .36 * shade * (lock + transit * desk);
    if (orbiting.w > .001) {
        vec3 ship = center + orbiting.xyz;
        vec2 uv = ((p - offset) * (ship.z / lens) - ship.xy) / (.12 * orbiting.w) + .5;
        bool behind = r2 < 1. && ship.z > dot(ray, center) - sqrt(max(0., 1. - r2));
        if (!behind && all(lessThan(abs(uv - .5), vec2(.48)))) {
            float first = floor(tile);
            vec4 sprite = mix(craft(first, uv), craft(min(first + 1., 95.), uv), fract(tile));
            rgb = rgb * (1. - sprite.a) + sprite.rgb;
        }
    }
    if (clockShade > 0.) {
        vec2 d = (qt_TexCoord0 * size - clockArea.xy) / max(vec2(1.), clockArea.zw);
        float localLight = exp2(-3. * dot(d, d)) * smoothstep(.16, .72, rgb.g);
        rgb *= 1. - .38 * clockShade * localLight;
    }
    float vignette = dot(qt_TexCoord0-.5, qt_TexCoord0-.5);
    rgb *= 1. - mix(.60,.09,day) * vignette;
    float dither = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(.06711056,.00583715)))) - .5;
    fragColor = vec4(clamp(rgb + dither/255., 0., 1.),1.) * qt_Opacity;
}
