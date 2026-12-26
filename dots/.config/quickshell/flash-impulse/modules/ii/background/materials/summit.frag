VARYING vec2 texCoords;
void MAIN() {
    vec3 rock = texture(surface, texCoords).rgb;
    vec2 channels = texture(occlusionMap, texCoords).rg;
    float ao = mix(channels.r, channels.g, response.w);
    vec3 lit = pow(rock * mix(1.,response.x,darkState), vec3(mix(1.,response.y,darkState)));
    vec3 gray = vec3(dot(lit,vec3(.299,.587,.114)));
    vec3 shadow = mix(ambientTint.rgb,vec3(.8),ao) * pow(ao,ambientTint.w);
    FRAGCOLOR = vec4(mix(lit,gray,response.z*darkState) * mix(vec3(1.),shadow,darkState),1.);
}
