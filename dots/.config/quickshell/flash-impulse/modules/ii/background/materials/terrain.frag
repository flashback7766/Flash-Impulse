VARYING vec2 texCoords;
void MAIN() {
    FRAGCOLOR = vec4(texture(surface,texCoords).rgb,1.);
}
