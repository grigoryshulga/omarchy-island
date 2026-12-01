#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  vec2 size;
  float pitch;
  float amount;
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
  float alpha = strength * (0.29 + 0.70 * dotMask * coverage);
  fragColor = vec4(0.0, 0.0, 0.0, alpha * qt_Opacity);
}
