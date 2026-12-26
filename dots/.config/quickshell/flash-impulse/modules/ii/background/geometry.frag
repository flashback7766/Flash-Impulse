#version 440
#extension GL_GOOGLE_include_directive : enable
#define GLASS
#include "super.glsl"

const vec3 ray = vec3(0.,0.,1.);

// Analytic cap and side intervals reject empty pixels. Only the narrow
// rounded lip needs a few small steps toward the actual surface.
float cylinder(vec3 eye, vec4 body, vec4 shaft, out vec3 normal, out float rim) {
    vec3 n = normalize(shaft.xyz);
    vec3 v = eye-body.xyz;
    float h = dot(n,v), slope = n.z;
    vec3 rv = v - n*h, rd = ray - n*slope;
    float a = max(1.e-6,dot(rd,rd)), b = dot(rv,rd);
    float det = b*b - a*(dot(rv,rv)-body.w*body.w);
    if (det <= 0. || body.w < .025) return 200.;
    vec2 wall = (vec2(-1.,1.)*sqrt(det)-b)/a;
    vec2 cap = (vec2(-1.,1.)*shaft.w-h)/(abs(slope)<1.e-6 ? 1.e-6 : slope);
    float t = max(wall.x,min(cap.x,cap.y));
    float end = min(wall.y,max(cap.x,cap.y));
    if (end < t) return 200.;
    float bevel = min(shaft.w*.62,body.w*.10);
    vec2 core = vec2(body.w,shaft.w)-bevel;
    for (int i=0; i<6; ++i) {
        vec3 radial = rv+t*rd;
        float height = h+t*slope;
        float dist = length(radial);
        vec2 delta = vec2(dist,abs(height))-core;
        vec2 corner = max(delta,vec2(0.));
        float stepLength = length(corner)-bevel;
        if (stepLength < .003) {
            normal = normalize(radial*(corner.x/max(.0001,dist))+n*sign(height)*corner.y);
            rim = smoothstep(body.w-.8*bevel-.10,body.w,dist);
            return t;
        }
        t += stepLength;
        if (t > end) break;
    }
    return 200.;
}


vec3 plastic(vec3 n, vec3 local, float rim, float violet, float cool) {
    vec3 a = mix(vec3(.90,.075,.23),vec3(.075,.34,.94),cool);
    vec3 b = mix(vec3(.99,.57,.61),vec3(.39,.91,1.),cool);
    vec3 c = mix(vec3(.27,.012,.11),vec3(.018,.056,.36),cool);
    vec3 base = mix(a,vec3(.43,.34,.85),violet);
    vec3 light = mix(b,vec3(.90,.78,.98),violet);
    vec3 shadow = mix(c,vec3(.082,.04,.18),violet);
    float key = dot(n,normalize(vec3(-.63,.74,-.34)));
    float side = sat(.47+key*.33+dot(local,vec3(-.18,.28,-.11)));
    float edge = pow(1.-abs(n.z),3.);
    vec3 color = mix(shadow,base,smoothstep(-.03,.58,side));
    color = mix(color,light,smoothstep(.35,1.,side));
    color *= (1.-.15*night)+.11*local.y;
    vec3 r = reflect(ray,n);
    float strip = exp(-18.*abs(r.x+.56*r.y+.36));
    return color + (.14*strip + .26*edge + rim*(.07+.33*strip))*vec3(1.,.91,.95);
}

void main() {
    vec2 p = plane();
    p.y -= .14*ambient;
    float aspect = viewport.x / max(viewport.y,1.);
    float angle = smoothstep(.55,1.72,aspect)*1.21;
    float cool = step(1.5,variant);
    vec2 drift = pointer * (1.-stage);
    vec2 screen = rot(angle + .06*stage) * (vec2(p.x,-p.y) - vec2(.045,0.) - .013*drift);
    float lens = mix(23.,27.,stage) * mix(1.36,1.,smoothstep(.75,1.5,aspect));
    vec2 center = mix(vec2(.1,.2),vec2(.92,6.2),ambient);
    vec3 eye = vec3(center + screen * (lens + ambient*17.)/zoom,-60.);
    vec3 backdrop = mix(vec3(1.,.93,.92),vec3(.86,.93,1.),cool);
    vec3 dark = mix(vec3(.068,.018,.06),vec3(.026,.035,.102),cool);
    vec3 sky = mix(backdrop,dark,night);
    sky += vec3(.12,.09,.1)*exp(-5.*dot(p,p)) - (.08-.064*night)*length(p);
    sky = mix(sky,vec3(0.),ambient);

    vec4 bodies[6] = vec4[6](body1,body2,body3,body4,body5,body6);
    vec4 axes[6] = vec4[6](axis1,axis2,axis3,axis4,axis5,axis6);
    float front = 200., glass = 200., bevel = 0., lip = 0., purple = 0.;
    vec3 normal = vec3(0.), pane = vec3(0.), local = vec3(0.);
    float ao = 0.;
    for (int i=0; i<6; ++i) {
        vec4 b = bodies[i];
        bool clear = i==1 || i==4;
        vec3 n;
        float rim;
        float hit = cylinder(eye,b,axes[i],n,rim);
        vec2 delta = (eye.xy-b.xy-vec2(.51,-.87))/max(.1,b.w);
        ao += (clear ? .05 : .16) * exp(-1.5*dot(delta,delta));
        if (clear && hit < glass) {
            glass = hit;
            pane = n;
            lip = rim;
        } else if (!clear && hit < front) {
            front = hit;
            normal = n;
            local = (eye+ray*hit-b.xyz)/b.w;
            purple = i==3 ? 1. : 0.;
            bevel = rim;
        }
    }
    vec3 rgb = sky*(1.-ao);
    if (front < 200.) {
        rgb = plastic(normal,local,bevel,purple,cool)*(1.-.45*ao);
    }
    if (glass < front) {
        vec3 r = reflect(ray,pane);
        float edge = pow(1.-abs(pane.z),2.);
        float sheen = exp(-8.*abs(r.y+.45*r.x+.32+.48*p.x));
        vec3 tint = mix(vec3(.56,.74,.99),vec3(.66,.95,1.),cool);
        vec3 reflection = tint*(.54+.35*sheen+.14*p.y);
        rgb = mix(rgb,reflection,.25+.45*edge+.24*lip);
        rgb += (.17*sheen+.25*lip+.2*edge)*vec3(.83,.92,1.);
    }
    finish(rgb * (1.-.48*ambient));
}
