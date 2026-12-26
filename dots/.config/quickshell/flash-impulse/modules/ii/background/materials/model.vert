VARYING vec3 worldPoint;
VARYING vec3 worldNormal;
VARYING vec2 texCoords;

void MAIN() {
    POSITION = MODELVIEWPROJECTION_MATRIX * vec4(VERTEX, 1.);
    worldPoint = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
    worldNormal = normalize(NORMAL_MATRIX * NORMAL);
    texCoords = UV0;
}
