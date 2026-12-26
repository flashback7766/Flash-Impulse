// Shared camera, input and contrast controls. The importer's preview
// renderer supplies individual uniforms instead of Qt's std140 block.
#ifdef POSTER
#define U uniform
#else
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
#define U
#endif
    U vec2 viewport;
    U vec2 pointer;
    U vec2 contact;
    U vec4 clockArea;
    U float clockShade;
    U float wave;
    U float night;
    U float stage;
    U float ambient;
    U float variant;
    U float accent;
    U float zoom;
#ifdef GLASS
    U vec4 body1; U vec4 body2; U vec4 body3;
    U vec4 body4; U vec4 body5; U vec4 body6;
    U vec4 axis1; U vec4 axis2; U vec4 axis3;
    U vec4 axis4; U vec4 axis5; U vec4 axis6;
#endif
#ifndef POSTER
};
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
#define TEX(n) layout(binding=n) uniform sampler2D
#else
in vec2 qt_TexCoord0;
out vec4 fragColor;
#define TEX(n) uniform sampler2D
const float qt_Opacity = 1.0;
#endif
#undef U

const float PI = 3.14159265;
float sat(float x) { return clamp(x, 0., 1.); }
mat2 rot(float a) { return mat2(cos(a),sin(a),-sin(a),cos(a)); }
float hash(vec2 uv) {
    vec3 p = fract(vec3(uv.xyx) * vec3(.1031,.1030,.0973));
    p += dot(p,p.yzx + 33.33);
    return fract((p.x+p.y)*p.z);
}
vec2 plane() {
    vec2 p = (qt_TexCoord0 - .5) * viewport / max(1., viewport.y);
    if (wave < 1.) {
        vec2 d = (qt_TexCoord0 - contact) * viewport / max(1.,viewport.y);
        float r = length(d) - .94 * wave;
        p += d * .022 * exp(-120.*r*r) * sin(32.*r) * (1.-wave);
    }
    return p;
}
// 16:10 reference composition with a central crop for portrait outputs.
vec2 cover(vec2 p) {
    return p / vec2(max(1.6,viewport.x/viewport.y),max(1.,viewport.x/viewport.y/1.6));
}
vec3 stars(vec2 p, float factor) {
    vec2 cells = p * 103.;
    float n = hash(floor(cells));
    vec2 d = fract(cells) - .2 - .6 * vec2(fract(n*61.),fract(n*121.));
    float light = smoothstep(.974,1.,n)*exp(-dot(d,d)*235.);
    return factor * (vec3(.011,.018,.038) + light*vec3(.62,.73,.86));
}
void finish(vec3 rgb) {
    if (clockShade > .001) {
        vec2 r = max(clockArea.zw * .65,vec2(50.));
        vec2 q = (qt_TexCoord0*viewport-clockArea.xy)/r;
        rgb *= 1. - .6 * clockShade * (1.-smoothstep(.5,2.1,length(q)));
    }
    float grain = (hash(floor(qt_TexCoord0 * viewport))-.5)/255.;
    fragColor = vec4(clamp(rgb + grain*(1.-ambient),0.,1.),1.) * qt_Opacity;
}
