#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float flip;
};
layout(binding = 1) uniform sampler2D source;

// Turns over the light/dark of the grey text and glyphs of a bar, keeping their tint, and
// leaves coloured icons as they are. `flip` (0..1) eases between both. Keep the mapping in
// step with core/BarInk.js, which decides when it is worth doing.
void main() {
    vec4 pixel = texture(source, qt_TexCoord0);
    vec3 color = pixel.a > 0.0 ? pixel.rgb / pixel.a : pixel.rgb;
    float spread = max(color.r, max(color.g, color.b)) - min(color.r, min(color.g, color.b));
    float neutral = 1.0 - smoothstep(0.16, 0.34, spread);
    float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
    vec3 turned = clamp(color + (1.0 - 2.0 * luma) * 0.94, 0.0, 1.0);
    color = mix(color, turned, neutral * flip);
    fragColor = vec4(color * pixel.a, pixel.a) * qt_Opacity;
}
