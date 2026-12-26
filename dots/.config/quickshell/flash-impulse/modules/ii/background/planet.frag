#version 440
#extension GL_GOOGLE_include_directive : enable
#define CAMERA
#define LAND
#include "super.glsl"

TEX(1) map1; // equirectangular globe
TEX(2) map2; // cloud density and night lights, or Martian normal map
TEX(3) map3; // local landing
TEX(4) map4; // mesh depth
TEX(5) map5; // intermediate approach

// Intersect the imported pinhole camera with the source unit sphere.
// Compute texture gradients before branching at its silhouette.
vec3 planetView(vec2 p, bool earth) {
    vec3 eye = view0.xyz;
    float aod = view5.x;
    vec3 ray = cameraRay(p);
    float center = -dot(eye,ray);
    vec3 chord = eye + center*ray;
    float d = length(chord);
    float px = max(.00001, fwidth(d));
    float limb = sqrt(max(0., 1.-d*d));
    vec3 n = normalize(chord - limb*ray);
    // The planet keeps its longitude across animator changes. Rotate
    // only the map coordinates, leaving the light in the tilted frame.
    vec3 mapped = n;
    mapped.xz = rot(radians(view5.w)) * mapped.xz;
    vec2 uv = globeUV(mapped);
    vec2 dx = seam(dFdx(uv)), dy = seam(dFdy(uv));
    vec3 haze = earth ? vec3(.19,.55,1.) : vec3(1.,.44,.22);
    float rim = max(0.,d-1.);
    vec2 skyUV = .5 + cover(p) * .96;
    vec3 sky = skyMotion.w > 0. ? starField(map3,ray)
        : (relief > 0. ? texture(map3,skyUV).rgb : stars(p,1.)) * .92;
    sky *= 1.-aod;
    sky += haze*(.34*exp(-rim*138.)+.086*exp(-rim*17.))*(1.-.9*aod);
    if (d > 1.+px || center < 0.) return sky;
    vec3 ground = textureGrad(map1,uv,dx,dy).rgb;
    vec3 weather = textureGrad(map2,uv,dx,dy).rgb;
    vec3 sun = normalize(view3.xyz);
    float light = dot(n,sun);
    float fresnel = pow(1.-limb,3.);
    vec3 color;
    if (earth) {
        float clouds = weather.r;
        float day = smoothstep(-.19,.12,light);
        vec3 lit = mix(ground*1.22,vec3(.94,.97,1.),clamp(clouds*1.22,0.,1.));
        lit *= .63 + .50*max(light,0.);
        vec3 cities = vec3(1.,.64,.27) * min(1., weather.g*2.6) * (1.-.64*clouds);
        vec3 shade = ground*vec3(.08,.13,.25)+vec3(.006,.017,.05)+cities;
        color = mix(shade,lit,day) + haze*(.08+.47*fresnel)*(.3+.7*day);
        color = min(color,vec3(.77)) + .23*(1.-exp(-max(vec3(0.),color-.77)/.23));
    } else {
        vec3 tangent = normalize(vec3(-n.z,0.,n.x));
        vec3 slope = normalize(n + 1.85*((weather.r-.5)*tangent+(weather.g-.5)*cross(n,tangent)));
        float intensity = smoothstep(-.32,.6,dot(slope,sun));
        color = ground*mix(vec3(.125,.108,.156),vec3(1.35,1.19,1.12),intensity);
        color += vec3(.14,.058,.03)*smoothstep(-.48,.8,light);
    }
    color += haze*fresnel*(.18+.65*smoothstep(-.38,.36,light));
    return mix(color*(1.-.38*aod),sky,smoothstep(1.-.75*px,1.+.75*px,d));
}

vec3 orbit(vec2 p, float lift, bool earth) {
    float rise = smoothstep(.45,1.,lift);
    float far = smoothstep(.0,1.,ambient);
    float r = mix(.94*exp(2.48*(1.-rise)), min(.172,.38*viewport.x/viewport.y), far);
    vec2 center = mix(vec2(.24,.67)*rise,vec2(0.,.20),far);
    center.x *= min(viewport.x/viewport.y, 1.0);
    vec2 xy = (p-center-.024*pointer*(1.-far)) / r;
    float d = length(xy);
    vec3 sky = stars(p+vec2(.064*stage+.073*ambient, .13*rise), 1.-far);
    vec3 haze = earth ? vec3(.19,.55,1.) : vec3(1.,.44,.22);
    float rim = max(0.,d-1.);
    sky += haze * (.34*exp(-rim*138.)+.086*exp(-rim*17.)) * (1.-.9*far);
    if (d > 1.005) return sky;
    vec3 n = normalize(vec3(xy.x,-xy.y,sqrt(max(.000001,1.-d*d))));
    vec3 v = n;
    v.xy = rot((.44*rise+.87*far)*mix(1.,-1.,step(3.,variant)))*v.xy;
    v.yz = rot(.13+.41*rise-.29*far)*v.yz;
    float lon = earth ? (variant < 1.5 ? .46 : variant < 2.5 ? .79 : variant < 3.5 ? .39
                        : variant < 4.5 ? .558 : .48) : .20+.125*variant;
    vec2 uv = vec2(fract(atan(v.x,v.z)/(2.*PI) + lon + .119*rise + .28*far),
                   .5-asin(clamp(v.y,-1.,1.))/PI);
    vec2 dx = dFdx(uv), dy = dFdy(uv);
    dx.x -= round(dx.x);
    dy.x -= round(dy.x);
    vec3 ground = textureGrad(map1,uv,dx,dy).rgb;
    vec3 weather = textureGrad(map2,uv,dx,dy).rgb;
    vec3 sun = normalize(vec3(-.82,.51,.02+.22*(1.-night)-.35*far));
    float light = dot(n,sun);
    float fresnel = pow(1.-n.z,3.);
    vec3 color;
    if (earth) {
        float clouds = textureGrad(map2,fract(uv+vec2(.019*rise+.026*far,0.)),dx,dy).r;
        float day = smoothstep(-.19,.12,light);
        vec3 lit = mix(ground*1.22,vec3(.94,.97,1.),clamp(clouds*1.22,0.,1.));
        lit *= .63 + .50*max(light,0.);
        vec3 cities = vec3(1.,.64,.27) * min(1., weather.g*2.6) * (1.-.64*clouds);
        vec3 shade = ground * vec3(.08,.13,.25) + vec3(.006,.017,.05) + cities;
        color = mix(shade,lit,day);
        color += haze * (.08+.47*fresnel)*(.30+.7*day);
        // Soft shoulder keeps texture in bright clouds at the sunlit limb.
        color = min(color,vec3(.77)) + .23*(1.-exp(-max(vec3(0.),color-.77)/.23));
    } else {
        vec3 slope = normalize(n + vec3(weather.rg-.5,0.)*1.85);
        float intensity = smoothstep(-.32,.6,dot(slope,sun));
        color = ground*mix(vec3(.125,.108,.156),vec3(1.35,1.19,1.12),intensity);
        color += vec3(.14,.058,.03) * smoothstep(-.48,.8,light);
    }
    color += haze * fresnel * (.18+.65*smoothstep(-.38,.36,light));
    return mix(color*(1.-.38*far),sky,smoothstep(.998,1.003,d));
}

// Local UV -> wider chart. Registered from landmarks in the day images.
// The night cuts share the same camera. Some charts face the other way.
vec2 approach(vec2 uv, float lift, bool earth) {
    mat2 basis;
    vec2 center;
    if (earth) {
        if (variant < 1.5) {
            basis = mat2(-.0334,.2469,.1582,.0222);
            center = vec2(.5029,.5145);
        } else if (variant < 2.5) {
            basis = mat2(-.4072,.0629,.0349,.2855);
            center = vec2(.4978,.5007);
        } else if (variant < 3.5) {
            basis = mat2(.0617,.104,.0558,-.0407);
            center = vec2(.5246,.497);
        } else if (variant < 4.5) {
            basis = mat2(-.6862,.1573,.1057,.4646);
            center = vec2(.5171,.2664);
        } else {
            basis = mat2(.0031,.337,.2051,.0173);
            center = vec2(.5322,.4777);
        }
    } else {
        float span = variant < 1.5 ? .467 : variant < 2.5 ? .3351
            : variant < 3.5 ? .5046 : variant < 4.5 ? .3181 : -.4482;
        basis = mat2(span,0.,0.,.625*span);
        center = vec2(.5003,variant < 1.5 || (variant > 2.5 && variant < 4.5) ? .478 : .5225);
    }
    float climb = smoothstep(.26,.69,lift);
    vec2 point = basis*(uv-.5);
    float scale = min(5.,.55/length(basis[0]));
    vec2 delta = (center-.5)*(1.-climb) + point*mix(1.,scale,climb);
    // The approach charts have a rounded, unpainted border. Ease into
    // the useful area at the corners of a landscape or very wide output.
    vec2 edge = max(abs(delta)-.28,vec2(0.));
    return .5 + sign(delta)*(min(abs(delta),vec2(.28))+.15*edge/(.15+edge));
}

void main() {
    bool earth = accent > .5;
    vec2 p = plane();
    if (view3.w > 0.) {
        // In the 3D player the actual land is drawn over the globe,
        // followed by the translucent chart with its own alpha texture.
        if (relief > 0.) {
            finish(planetView(p,earth));
            return;
        }
        // Projected fallback on systems without Qt Quick 3D.
        float dist = view4.y;
        float mid = sat(view4.x);
        bool close = view4.z >= view4.w;
        vec3 rgb = vec3(0.);
        if (!close) rgb = planetView(p, earth);
        if (dist > 0. && (mid > 0. || close)) {
            vec2 farUV = approach(.5 + cover(p) / max(.1,dist),0.,earth);
            vec2 offset = abs(farUV-.5);
            float edge = max(offset.x,offset.y);
            float coverage = 1. - smoothstep(.28,.49,edge);
            vec3 chart = texture(map5,farUV).rgb;
            if (close) {
                vec2 uv = .5 + cover(p) / (max(zoom,1.09)*max(.001,dist));
                vec2 extent = abs(uv-.5);
                float z = texture(map4,uv).r-.45;
                uv += (.006+.022*z)*pointer;
                rgb = mix(texture(map3,uv).rgb,chart,smoothstep(.46,.495,max(extent.x,extent.y)));
            }
            rgb = mix(rgb,chart,mid*coverage);
        }
        finish(rgb);
        return;
    }
    float lift = stage;
    float takeoff = smoothstep(0.,.65,lift);
    vec3 color = vec3(0.);
    if (lift < .75) {
        vec2 q = cover(p);
        q = rot(.19*takeoff) * q * (1.+.38*takeoff);
        vec2 uv = .5 + q / max(zoom,1.09);
        float z = texture(map4,uv).r-.45;
        uv += (.006+.022*z)*pointer;
        uv += vec2(-.083,.096)*z*sin(PI*takeoff);
        vec3 close = texture(map3,uv).rgb;
        close *= 1.-.22*dot(q,q);
        close *= mix(vec3(1.04,1.02,1.),vec3(1.08,1.12,1.15),night);
        vec2 farUV = approach(uv,lift,earth);
        vec3 middle = texture(map5,farUV).rgb;
        float edge = max(abs(uv.x-.5),abs(uv.y-.5));
        float distanceMix = max(smoothstep(.10,.32,lift),smoothstep(.45,.497,edge)*smoothstep(.0,.14,lift));
        color = mix(close,middle,distanceMix);
        vec3 air = earth ? vec3(.61,.8,1.) : vec3(.89,.47,.28);
        color = mix(color,air,.22*sin(PI*takeoff)*(1.-.4*night));
    }
    if (lift > .41) {
        vec3 world = orbit(p,lift,earth);
        color = mix(color,world,smoothstep(.41,.75,lift));
    }
    finish(color);
}
