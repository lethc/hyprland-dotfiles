#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 qt_TexCoord0;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float edge;
    vec4 sourceRect;
    vec4 targetRect;
    float contentOpacity;
};
void main() {
    vec2 uv = qt_MultiTexCoord0;
    qt_TexCoord0 = uv;
    vec2 start = sourceRect.xy + uv * sourceRect.zw;
    vec2 end = targetRect.xy + uv * targetRect.zw;
    float along = edge < 0.5 ? uv.y : (edge < 1.5 ? 1.0 - uv.x : uv.x);
    float gather = smoothstep(0.0, 0.55, progress);
    float neck = gather * along * along;
    float stretch = gather * along * along * along * 0.9;
    vec2 warped;
    if (edge < 0.5)
        warped = vec2(mix(start.x, end.x, neck), mix(start.y, end.y, stretch));
    else
        warped = vec2(mix(start.x, end.x, stretch), mix(start.y, end.y, neck));
    vec2 position = mix(warped, end, smoothstep(0.36, 1.0, progress));
    gl_Position = qt_Matrix * vec4(position, 0.0, 1.0);
}
