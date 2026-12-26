#version 440
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 viewport;
    vec4 area;
    float level;
};
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
void main() {
    vec2 p = (qt_TexCoord0 * viewport - area.xy) / max(area.zw * .65,vec2(50.));
    fragColor = vec4(0,0,0,qt_Opacity*.6*level*(1.-smoothstep(.5,2.1,length(p))));
}
