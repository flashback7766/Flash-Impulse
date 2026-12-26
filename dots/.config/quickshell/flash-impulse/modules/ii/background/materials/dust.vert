VARYING vec2 uv;
void MAIN() {
    float t = min(seconds,UV1.y/.02);
    vec3 delta = VERTEX + NORMAL*t*(UV1.y-.01*t) - cameraEye;
    vec3 view = vec3(dot(delta,cameraRight),dot(delta,cameraUp),-dot(delta,cameraForward));
    view.xy += UV0*UV1.x;
    POSITION = PROJECTION_MATRIX * vec4(view,1.);
    POSITION.xy += vec2(offset.x * PROJECTION_MATRIX[0][0] / PROJECTION_MATRIX[1][1], -offset.y) * 2. * POSITION.w;
    if (layerAlpha <= 0.) POSITION = vec4(2.,2.,2.,1.);
    uv = UV0+.5;
}
