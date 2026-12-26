VARYING vec2 texCoords;
void MAIN() {
    if (hideLand) discard;
    FRAGCOLOR = vec4(texture(surface,vec2(texCoords.x,1. - texCoords.y)).rgb,1.);
}
