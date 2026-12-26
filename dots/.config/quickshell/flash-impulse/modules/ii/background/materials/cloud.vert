// Cloud quads are batched once at import. Time is shared by every output.
// Position, velocity and acceleration are local to the mountain's parent.
VARYING vec2 corner;
VARYING vec4 state;
VARYING float tintRow;
void MAIN() {
    float u = fract(UV1.x + seconds / max(.001, UV1.y));
    float age = u * UV1.y;
    vec3 centre = VERTEX + age * (TANGENT + .5 * age * BINORMAL);
    float angle = COLOR.g + age * COLOR.b;
    float diameter = COLOR.r * mix(NORMAL.y, NORMAL.z, u);
    mat2 spin = mat2(cos(angle), sin(angle), -sin(angle), cos(angle));
    vec3 facing = vec3(diameter * (spin * UV0), 0.);
    vec3 offset = transpose(mat3(VIEW_MATRIX * MODEL_MATRIX)) * facing;
    POSITION = MODELVIEWPROJECTION_MATRIX * vec4(centre + offset, 1.);
    if (visibility <= 0.) POSITION = vec4(2.,2.,2.,1.);
    corner = UV0 + .5;
    tintRow = NORMAL.x;
    state = vec4(u, COLOR.a, u*63., visibility);
}
