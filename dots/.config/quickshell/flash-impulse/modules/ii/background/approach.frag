#version 440
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 viewport;
    vec4 pivot;
    vec4 quadCentre;
    vec3 quadU;
    vec3 quadV;
    float sizeFactor;
};
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D chart;
layout(binding = 2) uniform sampler2D maskMap;

mat2 rot(float a) { return mat2(cos(a),sin(a),-sin(a),cos(a)); }
// Ray-plane projection of Unity's Caver2 or Filament's Quad. The
// terrain and its child share the same camera-local scale and roll.
vec2 midUV(vec2 p, float scale) {
    vec2 point = rot(quadCentre.w) * p * pivot.w;
    vec3 ray = vec3(point.x,-point.y,1.);
    vec3 center = pivot.xyz + quadCentre.xyz*scale;
    vec3 normal = normalize(cross(quadU,quadV));
    float denom = dot(ray,normal);
    if (abs(denom) < .0001) return vec2(-1.);
    vec3 offset = (ray * (dot(center,normal) / denom) - center) / max(.00001,scale);
    return .5 + vec2(dot(offset,quadU), dot(offset,quadV));
}

void main() {
    vec2 point = (qt_TexCoord0-.5) * viewport / max(1., viewport.y);
    vec2 uv = midUV(point, sizeFactor);
    vec2 edge = abs(uv-.5);
    float alpha = texture(maskMap, uv).r * (1.-step(.5,max(edge.x,edge.y))) * qt_Opacity;
    fragColor = vec4(texture(chart,uv).rgb*alpha,alpha);
}
