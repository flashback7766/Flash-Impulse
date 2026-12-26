#version 440
#extension GL_GOOGLE_include_directive : enable
#include "super.glsl"

TEX(1) map1; // projected mountain
TEX(2) map2; // depth and silhouette
TEX(3) map3; // sky
TEX(4) map4; // cloud

void main() {
    vec2 p = plane();
    float transit = sin(PI*stage);
    vec2 base = cover(p);
    vec2 uv = base / mix(max(zoom,1.1)*1.22,1.055,stage) + vec2(.495,.5);
    uv += vec2(.038,-.027)*(1.-stage);
    vec2 tilt = vec2(-.054,.02)*transit + .014*pointer;
    // A low-passed height field keeps the sky and the ridge together
    // when the camera crosses the hard depth discontinuity at the peak.
    float relief = texture(map2,uv).g;
    uv += tilt * (relief - .42);
    // Let the ridge recede into black under the AOD clock.
    vec2 summit = p * vec2(.93,1.49) + vec2(.5,.07);
    uv = mix(uv,summit,ambient);
    vec3 depth = texture(map2,uv).rgb;
    float z = depth.b;
    float coverage = depth.r;
    vec3 rock = texture(map1,uv).rgb / max(coverage, .15);
    vec3 air = texture(map3,vec2(.5)+base*.78+.012*pointer).rgb;
    vec2 drift = vec2(.18*transit-.08*ambient,.026*stage) - .025*pointer;
    vec2 cloudUV = (base+vec2(.10,.045)+drift)*vec2(1.13,2.4)+.5;
    float cloud = texture(map4,clamp(cloudUV,0.,1.)).a;
    cloud *= 1.-smoothstep(.38,.5,max(abs(cloudUV.x-.5),abs(cloudUV.y-.5)));
    air += stars(p,step(5.5,variant)*.6);
    vec3 rgb = mix(air,rock,coverage);
    rgb = mix(rgb,air+.052,cloud*(.31+.4*transit)*smoothstep(.18,.8,z));
    float mask = (1.-smoothstep(.30,.5,abs(uv.x-.5))) * (1.-smoothstep(.32,.75,uv.y));
    vec3 low = rock*(.49+.63*rock.r)*mask*coverage;
    finish(mix(rgb,low,accent));
}
