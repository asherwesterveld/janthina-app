#version 460 core
precision highp float;

#include <flutter/runtime_effect.glsl>

// Auto-bound by Flutter's ImageFilter.shader
uniform vec2 uSize;
uniform sampler2D uTexture;

// Custom uniforms (float indices 2..10)
uniform vec4 uArtRect;   // normalized left, top, width, height in [0, 1]
uniform vec4 uBgColor;   // r, g, b, isLight (0.0 dark / 1.0 light)
uniform float uStrength; // 0..1

out vec4 fragColor;

vec4 sampleArt(vec2 p) {
  vec2 minUv = uArtRect.xy + vec2(0.003);
  vec2 maxUv = uArtRect.xy + uArtRect.zw - vec2(0.003);
  vec2 clamped = clamp(p, minUv, maxUv);
#ifdef IMPELLER_TARGET_OPENGLES
  clamped.y = 1.0 - clamped.y;
#endif
  return texture(uTexture, clamped);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));
  vec2 artSize = max(uArtRect.zw, vec2(0.001));
  vec2 local = (uv - uArtRect.xy) / artSize;

  // Distance outside the sharp inner core (6% sides, 10% top, 14% bottom)
  float dX = max(max(0.0, 0.06 - local.x), max(0.0, local.x - 0.94));
  float dTop = max(0.0, 0.10 - local.y);
  float dBot = max(0.0, local.y - 0.86);
  float dist = length(vec2(dX * 1.15, max(dTop, dBot)));

  float blurR = clamp(pow(dist, 1.35) * 0.22, 0.0, 0.085) * uStrength;

  // Aspect-corrected 25-tap 3-ring Gaussian kernel
  float aspect = uSize.x / max(uSize.y, 1.0);
  vec2 scale = vec2(blurR, blurR * aspect);

  vec4 sum = sampleArt(uv) * 0.16;
  float total = 0.16;

  // Ring 1 (0.35x)
  float w1 = 0.055;
  vec2 r1 = scale * 0.35;
  sum += sampleArt(uv + vec2( 1.0,  0.0) * r1) * w1;
  sum += sampleArt(uv + vec2(-1.0,  0.0) * r1) * w1;
  sum += sampleArt(uv + vec2( 0.0,  1.0) * r1) * w1;
  sum += sampleArt(uv + vec2( 0.0, -1.0) * r1) * w1;
  sum += sampleArt(uv + vec2( 0.707,  0.707) * r1) * w1;
  sum += sampleArt(uv + vec2(-0.707,  0.707) * r1) * w1;
  sum += sampleArt(uv + vec2( 0.707, -0.707) * r1) * w1;
  sum += sampleArt(uv + vec2(-0.707, -0.707) * r1) * w1;
  total += w1 * 8.0;

  // Ring 2 (0.68x)
  float w2 = 0.035;
  vec2 r2 = scale * 0.68;
  sum += sampleArt(uv + vec2( 0.924,  0.383) * r2) * w2;
  sum += sampleArt(uv + vec2(-0.924,  0.383) * r2) * w2;
  sum += sampleArt(uv + vec2( 0.924, -0.383) * r2) * w2;
  sum += sampleArt(uv + vec2(-0.924, -0.383) * r2) * w2;
  sum += sampleArt(uv + vec2( 0.383,  0.924) * r2) * w2;
  sum += sampleArt(uv + vec2(-0.383,  0.924) * r2) * w2;
  sum += sampleArt(uv + vec2( 0.383, -0.924) * r2) * w2;
  sum += sampleArt(uv + vec2(-0.383, -0.924) * r2) * w2;
  total += w2 * 8.0;

  // Ring 3 (1.0x)
  float w3 = 0.015;
  vec2 r3 = scale;
  sum += sampleArt(uv + vec2( 1.0,  0.0) * r3) * w3;
  sum += sampleArt(uv + vec2(-1.0,  0.0) * r3) * w3;
  sum += sampleArt(uv + vec2( 0.0,  1.0) * r3) * w3;
  sum += sampleArt(uv + vec2( 0.0, -1.0) * r3) * w3;
  sum += sampleArt(uv + vec2( 0.707,  0.707) * r3) * w3;
  sum += sampleArt(uv + vec2(-0.707,  0.707) * r3) * w3;
  sum += sampleArt(uv + vec2( 0.707, -0.707) * r3) * w3;
  sum += sampleArt(uv + vec2(-0.707, -0.707) * r3) * w3;
  total += w3 * 8.0;

  vec3 blurred = (sum / total).rgb;

  // Slow, smooth readability fade into uBgColor.rgb
  float isLight = uBgColor.a;
  float fadeTop = smoothstep(0.06, 0.65, dTop) * mix(0.22, 0.52, isLight);
  float fadeBot = smoothstep(0.08, 0.75, dBot) * mix(0.74, 0.88, isLight);
  float fadeSide = smoothstep(0.0, 0.08, dX) * mix(0.12, 0.16, isLight);
  float fade = clamp(max(max(fadeTop, fadeBot), fadeSide), 0.0, 0.94) * uStrength;

  fragColor = vec4(mix(blurred, uBgColor.rgb, fade), 1.0);
}
