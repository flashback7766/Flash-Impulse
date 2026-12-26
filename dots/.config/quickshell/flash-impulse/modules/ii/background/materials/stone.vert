VARYING vec3 point;
VARYING vec3 normal;
VARYING vec2 uv;
void MAIN() {
    point = VERTEX;
    normal = NORMAL;
    uv = UV0;
    vec3 delta = point-cameraEye;
    vec3 view = vec3(dot(delta,cameraRight),dot(delta,cameraUp),-dot(delta,cameraForward));
    POSITION = PROJECTION_MATRIX * vec4(view,1.);
    POSITION.xy += vec2(offset.x * PROJECTION_MATRIX[0][0] / PROJECTION_MATRIX[1][1], -offset.y) * 2. * POSITION.w;
    if (layerAlpha <= 0.) POSITION = vec4(2.,2.,2.,1.);
}
