VARYING vec3 worldPoint;
VARYING vec3 worldNormal;
VARYING vec2 texCoords;
// Unlit Qt material. The direction, strength and pose weights come from
// different Unity animation bindings, including the independent night rig.
void MAIN() {
    vec3 n = normalize(worldNormal);
    vec3 v = normalize(CAMERA_POSITION - worldPoint);
    vec3 l = normalize(vec3(lamp.xy, -lamp.z));
    float diffuse = dot(n,l);
    float gloss = pow(max(0., dot(reflect(-l,n),v)), 12.);
    float rim = pow(1. - clamp(dot(n,v),0.,1.),2.5);
    vec3 core = mix(vec3(.91,.08,.25),vec3(.07,.33,.86),blue);
    vec3 bright = mix(vec3(1.,.64,.68),vec3(.5,.94,1.),blue);
    core = mix(core,vec3(.43,.34,.85),violet);
    bright = mix(bright,vec3(.87,.79,.99),violet);
    float falloff = clamp(.44 + .33*diffuse + .09*(1.+n.y) - .09*night, 0., 1.);
    vec3 tint = mix(core*vec3(.29,.12,.46),core,smoothstep(-.04,.46,falloff));
    tint = mix(tint,bright,smoothstep(.42,1.,falloff));
    float gain = .52 + .12*lamp.w + .12*weights.b + .06*weights.g;
    vec3 color = tint * gain + (.16*rim + .14*gloss)*bright;
    FRAGCOLOR = vec4(color, 1.);
}
