VARYING vec2 uv;
void MAIN() {
    FRAGCOLOR = texture(sheet,uv) * vec4(.65566,1.,.89023,1.);
}
