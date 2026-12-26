VARYING vec2 corner;
VARYING vec4 state;
VARYING float tintRow;

vec4 frame(float index) {
    vec2 cell = vec2(mod(index,8.),7.-floor(index/8.));
    vec2 uv = (cell + clamp(corner,.002,.998)) * .125;
    if (state.y < 2.) return texture(sheetOne, uv);
    if (state.y < 3.5) return texture(sheetThree, uv);
    if (state.y < 4.5) return texture(sheetFour, uv);
    return texture(sheetFive, uv);
}

void MAIN() {
    float index = floor(state.z);
    vec4 puff = mix(frame(index),frame(min(63.,index+1.)),fract(state.z));
    vec4 tint = texture(gradientMap,vec2(state.x,1.-tintRow));
    FRAGCOLOR = puff * tint * vec4(1.46,1.46,1.46,state.w);
}
