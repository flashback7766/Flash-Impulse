VARYING vec3 worldPoint;
VARYING vec3 worldNormal;
VARYING vec2 texCoords;
vec4 sheet(vec2 p, vec4 motion, float col) {
    vec2 uv = p * (vec2(1.) + motion.zw) + motion.xy + .5;
    float mask = 1.-smoothstep(.46,.5,max(abs(uv.x-.5),abs(uv.y-.5)));
    // Both atlas rows have their own animated scale and offset.
    vec2 tc = (clamp(uv,.002,.998) + vec2(col, 1.-face)) / vec2(3.,2.);
    return texture(atlas,tc) * mask;
}

void MAIN() {
    vec3 n = normalize(worldNormal);
    vec3 v = normalize(CAMERA_POSITION - worldPoint);
    vec3 r = reflect(-v,n);
    float edge = pow(1.-clamp(dot(n,v),0.,1.),2.);
    float sheen = exp(-6.*abs(r.y+.45*r.x+.32));
    vec2 p = worldPoint.xy / ((100.-worldPoint.z)*.352654);
    p *= vec2(2.,1.);
    vec4 image = sheet(p,atlasAod,0.)*weights.r
               + sheet(p,atlasLock,1.)*weights.g
               + sheet(p,atlasHome,2.)*weights.b;
    vec3 tint = mix(vec3(.65,.76,1.),vec3(.66,.95,1.),blue);
    vec3 glass = tint * (.59+.29*sheen+.14*edge);
    glass += .27 * image.rgb;
    float alpha = clamp(.24 + .51*edge+.15*sheen+.18*image.a, .09,.91);
    FRAGCOLOR = vec4(glass * (.52 + .12*lamp.w),alpha);
}
