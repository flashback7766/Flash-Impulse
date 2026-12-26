#version 440
#extension GL_GOOGLE_include_directive : enable
#define CAMERA
#define RINGS
#include "super.glsl"

TEX(1) map1;
TEX(2) map2;
TEX(3) map3;
TEX(4) map4;

vec3 projectedRings(float radius, float spread) {
    // Radii and UV range of the Circle mesh under the 2.6x Rings node.
    float s = (radius/2.6 - .491) / .5026;
    float w = max(.0001,spread / 1.30676);
    return textureGrad(map2,vec2(clamp(s,0.,1.),.5),vec2(w,0.),vec2(0.)).rgb
        * smoothstep(-w,w,s)*(1.-smoothstep(1.-w,1.+w,s));
}
vec3 saturnView(vec2 p) {
    vec3 eye = view0.xyz;
    vec3 ray = cameraRay(p-.01*pointer*(1.-stage));
    float along = -dot(eye,ray);
    vec3 chord = eye+along*ray;
    float d = length(chord);
    float px = max(.00001, fwidth(d));
    float z = sqrt(max(0.,1.-d*d));
    vec3 n = normalize(chord-z*ray);
    vec2 uv = globeUV(n);
    vec3 sun = normalize(view3.xyz);
    float aod = view5.x;
    vec3 sky = skyMotion.w > 0. ? starField(map4,ray) :
        texture(map4,.5+mat2(skyMotion.y,skyMotion.z,-skyMotion.z,skyMotion.y)*cover(p)*.70).rgb*skyMotion.x;
    vec3 rgb = sky*(1.-aod);
    float edge = smoothstep(1.-px,1.+px,d);
    float light = smoothstep(-.23,.96,dot(n,sun));
    float shadowT = -n.y / (abs(sun.y) < .0001 ? .0001 : sun.y);
    float rShadow = length(n+shadowT*sun);
    vec3 shadowBand = projectedRings(rShadow,fwidth(rShadow));
    vec3 disk = textureGrad(map1,uv,seam(dFdx(uv)),seam(dFdy(uv))).rgb;
    float eclipse = shadowT > 0. ? shadowBand.b : 0.;
    vec3 tint = mix(vec3(1.50,1.04,.88),vec3(.88,1.02,1.23),night);
    vec3 globe = disk*tint*(.14+.97*light)*(1.-.55*eclipse);
    globe += vec3(.35,.41,.48)*pow(1.-z,3.)*(.19+.65*light);
    rgb += vec3(.18,.27,.32)*exp(-70.*abs(d-1.))*.35;
    if (along > 0.) rgb = mix(globe,rgb,edge);
    float t = -eye.y / (abs(ray.y) < .000001 ? .000001 : ray.y);
    vec3 hit = eye + t*ray;
    float radius = length(hit);
    vec3 band = projectedRings(radius,fwidth(radius));
    if (t > 0. && band.b > 0.) {
        vec3 base = band.rgg*view4.rgb*mix(vec3(1.75,1.14,.96),vec3(1.05,1.12,1.24),night);
        float parallelLight = dot(hit,sun);
        float lit = parallelLight > 0. ? 1. : mix(.17,1.,smoothstep(.93,1.035,length(hit-sun*parallelLight)));
        float coverage = t > along-z ? edge : 1.;
        rgb = mix(rgb,base*lit,band.b*coverage*view4.a);
    }
    return rgb*(1.-.35*aod);
}

vec3 rings(float r) {
    return texture(map2,vec2(clamp((r-1.19)*.804,.0,1.),.5)).rgb
        * smoothstep(1.18,1.2,r)*(1.-smoothstep(2.42,2.45,r));
}

void main() {
    vec2 p = plane();
    if (view3.w > 0.) {
        finish(saturnView(p));
        return;
    }
    float home = 1.-stage;
    float t = smoothstep(0.,1.,stage);
    float approach = sin(PI*stage);
    bool nearView = variant < 1.5;
    bool above = variant > 2.5;
    float r = mix(nearView ? .91 : above ? .49 : .315,.302,t);
    r *= 1.-.18*approach;
    r = mix(r,min(.114,.182*viewport.x/viewport.y),ambient);
    vec2 homeCenter = nearView ? vec2(.42,-.49) : above ? vec2(-.31,.31) : vec2(.085,.005);
    vec2 center = mix(mix(homeCenter,vec2(.12,.11),t),vec2(0.,.177),ambient);
    center.x *= min(1.,viewport.x/viewport.y);
    center += home*.016*pointer;
    float arc = mix(above ? .47 : -.42,.27,t) + .49*approach - .59*ambient;
    vec2 q = rot(-arc)*(p-center)/r;
    float elev = mix(above ? .56 : .34,.21,t)+.19*approach+.19*ambient;
    float ce = cos(elev), se = sin(elev);
    vec3 normal = vec3(0.,ce,-se);
    vec3 sun = normalize(vec3(-.91,-.47,.32+home*.28));
    vec2 background = p*.35+vec2(.5)+pointer*.01+vec2(.09*t,.08*approach);
    vec3 sky = texture(map4,clamp(background,.0,1.)).rgb;
    vec3 color = (sky*.85+stars(p+.11*t,.65))*(1.-ambient);
    float dist = length(q);
    float z = sqrt(max(.0,1.-dist*dist));
    vec3 pos = vec3(q,z);
    if (dist < 1.) {
        vec3 n = normalize(pos);
        vec2 uv = vec2(fract(.5+atan(n.x,n.z)/(2.*PI)+.12*t),.5+asin(clamp(dot(n,normal),-1.,1.))/PI);
        vec3 disk = texture(map1,uv).rgb;
        float light = smoothstep(-.23,.96,dot(n,sun));
        float shadowT = -dot(n,normal)/dot(sun,normal);
        float eclipse = shadowT > 0. ? rings(length(n+shadowT*sun)).b : 0.;
        vec3 tint = mix(vec3(1.50,1.04,.88),vec3(.88,1.02,1.23),night);
        color = disk * tint * (.14+.97*light) * (1.-.55*eclipse);
        color += vec3(.35,.41,.48) * pow(1.-z,3.) * (.19+.65*light);
    } else {
        color += vec3(.18,.27,.32) * exp(-70.*(dist-1.)) * (.35-.21*q.x);
    }
    // Test the ring plane against the visible hemisphere. The opposite
    // pass casts the globe's umbra into the same ring coordinate system.
    vec3 hit = vec3(q, q.y*ce/se);
    float radius = length(hit);
    if ((dist >= 1. || hit.z > z) && radius > 1.18 && radius < 2.45) {
        vec3 band = rings(radius);
        vec3 base = band.rgg * mix(vec3(1.75,1.14,.96),vec3(1.05,1.12,1.24),night);
        float along = dot(hit,sun);
        float light = along > 0. ? 1. : mix(.17,1.,smoothstep(.93,1.035,length(hit-sun*along)));
        vec2 particleUV = fract(vec2(atan(hit.z,hit.x)/PI+.18*stage,radius)*vec2(5.,1.2));
        vec2 stones = texture(map3,particleUV).rg;
        float sparkle = stones.g*stones.r*(.2+.8*home);
        color = mix(color,base*light,band.b) + sparkle*light;
    }
    finish(color*(1.-.35*ambient));
}
