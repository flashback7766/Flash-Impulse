VARYING vec3 point;
VARYING vec3 normal;
VARYING vec2 uv;
void MAIN() {
    vec3 p = dFdx(point), q = dFdy(point);
    vec2 a = dFdx(uv), b = dFdy(uv);
    vec3 n = normalize(normal);
    vec3 tangent = cross(q,n)*a.x + cross(n,p)*b.x;
    vec3 binormal = cross(q,n)*a.y + cross(n,p)*b.y;
    vec3 local = texture(reliefMap,uv).xyz*2.-1.;
    n = normalize(n*local.z + local.x*normalize(tangent) + local.y*normalize(binormal));
    vec3 albedo = texture(surface,uv).rgb;
    float light = max(0.,dot(n,normalize(sun)));
    vec3 c = albedo * (.14 + light);
    FRAGCOLOR = vec4(c,1.);
}
