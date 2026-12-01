#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  vec2 size;
  float pitch;
  float amount;
  float reveal;
  vec4 veilColor;
};

void main() {
  // Order the round braille cells with a fixed Bayer matrix. As the card
  // approaches the center, the dots fade without moving across the image.
  const int ranks[16] = int[16](0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5);
  vec2 grid = qt_TexCoord0 * size / pitch;
  ivec2 square = ivec2(floor(grid)) % 4;
  float threshold = (float(ranks[square.y * 4 + square.x]) + 0.5) / 16.0;
  float strength = clamp(amount, 0.0, 1.0);
  float coverage = smoothstep(threshold - 0.14, threshold + 0.14, strength * 0.82);
  float dotMask = 1.0 - smoothstep(0.27, 0.42, length(fract(grid) - 0.5));
  float shadow = strength * (0.29 + 0.70 * dotMask * coverage);
  if (reveal >= 1.0) {
    fragColor = vec4(0.0, 0.0, 0.0, shadow * qt_Opacity);
    return;
  }

  // First expose the centers of the dots along a rising diagonal. Recover
  // the full image behind that edge without leaving a static print behind.
  vec2 center = (floor(grid) + 0.5) * pitch / max(size, vec2(1.0));
  float sweep = clamp(dot(vec2(center.x, 1.0 - center.y), vec2(0.30, 0.70)), 0.0, 1.0);
  float age = reveal - (0.74 * sweep + 0.11 * threshold);
  float dots = dotMask * smoothstep(0.0, 0.07, age);
  float full = smoothstep(0.045, 0.14, age);
  vec4 veil = veilColor * ((1.0 - dots) * (1.0 - full));
  fragColor = vec4(veil.rgb, veil.a + (1.0 - veil.a) * shadow) * qt_Opacity;
}
