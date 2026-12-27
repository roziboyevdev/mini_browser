// One pass of a separable Gaussian blur whose radius fades out towards the
// bottom. A horizontal pass followed by a vertical one gives the progressive
// blur of the Haze library for Jetpack Compose.
//
// Adapted from ProgressiveBlurRenderEffect.kt of Haze,
// https://github.com/chrisbanes/haze
// Copyright 2024, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0
//
// Changes: written in GLSL, the gradient mask is computed instead of sampled,
// and the noise is blended in the last pass.

#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

// Set by the engine.
uniform vec2 uSize;
uniform sampler2D uContent;

// All lengths are in physical pixels.
uniform vec2 uDirection;
uniform float uBlurRadius;
uniform float uFadeStart;
uniform float uFadeEnd;
uniform float uNoise;

out vec4 fragColor;

const float kMaxRadius = 150.0;

vec4 sampleContent(vec2 coord) {
  // No flip on OpenGL ES, against the advice in the ImageFilter.shader docs:
  // the engine already hands over the content upright there.
  return texture(uContent, coord / uSize);
}

bool isInside(vec2 coord) {
  return coord.x >= 0.0 && coord.y >= 0.0 && coord.x <= uSize.x &&
         coord.y <= uSize.y;
}

// CSS and Compose "ease in": cubic-bezier(0.42, 0, 1, 1).
float easeIn(float x) {
  float t = x;
  for (int i = 0; i < 4; i++) {
    float s = 1.0 - t;
    float error = 1.26 * s * s * t + 3.0 * s * t * t + t * t * t - x;
    float slope = 1.26 * s * s + 3.48 * s * t;
    t = clamp(t - error / max(slope, 0.0001), 0.0, 1.0);
  }
  return t * t * (3.0 - 2.0 * t);
}

vec4 blur(vec2 coord, float radius) {
  float r = floor(radius + 0.5);
  float sigma = max(radius / 2.0, 1.0);
  float weightSum = 1.0;
  vec4 result = sampleContent(coord);

  // Incremental Gaussian (GPU Gems 3, chapter 40), reading two texels at once
  // through linear filtering.
  float a = exp(-0.5 / (sigma * sigma));
  float a2 = a * a;
  float g = a;
  float q = a2 * a;

  for (float i = 1.0; i < kMaxRadius; i += 2.0) {
    if (i >= r) {
      break;
    }
    float weightL = g;
    g *= q;
    q *= a2;
    float weightH = g;
    g *= q;
    q *= a2;
    float weight = weightL + weightH;
    vec2 offset = uDirection * (i + weightH / weight);

    if (isInside(coord - offset)) {
      result += weight * sampleContent(coord - offset);
      weightSum += weight;
    }
    if (isInside(coord + offset)) {
      result += weight * sampleContent(coord + offset);
      weightSum += weight;
    }
  }

  if (r < kMaxRadius && mod(r, 2.0) == 1.0) {
    vec2 offset = uDirection * r;
    if (isInside(coord - offset)) {
      result += g * sampleContent(coord - offset);
      weightSum += g;
    }
    if (isInside(coord + offset)) {
      result += g * sampleContent(coord + offset);
      weightSum += g;
    }
  }
  return result / weightSum;
}

float softLight(float source, float destination) {
  if (source <= 0.5) {
    return destination -
           (1.0 - 2.0 * source) * destination * (1.0 - destination);
  }
  float d = destination <= 0.25
                ? ((16.0 * destination - 12.0) * destination + 4.0) *
                      destination
                : sqrt(destination);
  return destination + (2.0 * source - 1.0) * (d - destination);
}

float noise(vec2 coord) {
  vec3 p = fract(vec3(coord.xyx) * 0.1031);
  p += dot(p, p.yzx + 33.33);
  return fract((p.x + p.y) * p.z);
}

void main() {
  vec2 coord = FlutterFragCoord().xy;
  float progress =
      clamp((coord.y - uFadeStart) / (uFadeEnd - uFadeStart), 0.0, 1.0);
  float intensity = 1.0 - easeIn(progress);

  vec4 color = blur(coord, uBlurRadius * intensity);
  if (uNoise > 0.0) {
    float grain = noise(floor(coord));
    vec3 lit = vec3(softLight(grain, color.r), softLight(grain, color.g),
                    softLight(grain, color.b));
    color.rgb = mix(color.rgb, lit, uNoise * intensity * color.a);
  }
  fragColor = color;
}
