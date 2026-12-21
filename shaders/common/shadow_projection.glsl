#ifndef VIBRANT_SHADOW_PROJECTION
#define VIBRANT_SHADOW_PROJECTION

uniform mat4 shadowModelView;
uniform mat4 shadowProjection;

const float shadowDetailScale = shadowDistance / min(shadowDistance, STABLE_SHADOW_RANGE);
const float shadowTexelSize = 1.0 / float(shadowMapResolution);

#if defined OVERWORLD && SHADOW_UPDATE_TICKS > 0
uniform sampler2D shadowCadenceSampler;
#endif

mat3 shadowViewBasis(vec2 phase) {
   #if defined OVERWORLD && SHADOW_UPDATE_TICKS > 0
      if (dot(phase, phase) < 0.5) return mat3(shadowModelView);
      // Iris uses Rx(90 degrees) * Rz(celestial turn) * Rx(sunPathRotation).
      float tiltCos = cos(radians(sunPathRotation));
      float tiltSin = sin(radians(sunPathRotation));
      return mat3(vec3(phase.x, 0.0, phase.y),
                  vec3(-phase.y * tiltCos, -tiltSin, phase.x * tiltCos),
                  vec3(phase.y * tiltSin, -tiltCos, -phase.x * tiltSin));
   #else
      return mat3(shadowModelView);
   #endif
}

// Anchor the raster to a world-space texel grid in the light's XY plane.
vec4 shadowMappingParameters(vec3 camera) {
   vec2 phase = vec2(0.0);
   #if defined OVERWORLD && SHADOW_UPDATE_TICKS > 0
      phase = texelFetch(shadowCadenceSampler, ivec2(0), 0).xy;
   #endif
   vec4 origin = shadowProjection * (shadowModelView[3] - vec4(shadowViewBasis(phase) * camera, 0.0));
   vec2 originInTexels = origin.xy * (0.5 * shadowDetailScale / shadowTexelSize);
   vec2 shift = (floor(originInTexels + 0.5) - originInTexels) * (2.0 * shadowTexelSize);
   return vec4(shift, phase);
}

vec4 snapShadowClip(vec4 clip, vec2 gridOffset) {
   clip.xy = clip.xy * shadowDetailScale + gridOffset;
   return clip;
}

vec3 shadowScreenPosition(vec3 cameraRelativePosition, vec4 mapping) {
   #if defined OVERWORLD && SHADOW_UPDATE_TICKS > 0
      vec4 viewPosition = vec4(shadowViewBasis(mapping.zw) * cameraRelativePosition, 0.0) + shadowModelView[3];
   #else
      vec4 viewPosition = shadowModelView * vec4(cameraRelativePosition, 1.0);
   #endif
   return snapShadowClip(shadowProjection * viewPosition, mapping.xy).xyz * 0.5 + 0.5;
}

vec3 shadowScreenDirection(vec3 direction, vec4 mapping) {
   #if defined OVERWORLD && SHADOW_UPDATE_TICKS > 0
      vec3 clip = (shadowProjection * vec4(shadowViewBasis(mapping.zw) * direction, 0.0)).xyz;
   #else
      vec3 clip = (shadowProjection * shadowModelView * vec4(direction, 0.0)).xyz;
   #endif
   clip.xy *= shadowDetailScale;
   return clip * 0.5;
}

vec3 shadowWorldLight(vec4 mapping, vec3 liveDirection) {
   #if defined OVERWORLD && SHADOW_UPDATE_TICKS > 0
      mat3 basis = shadowViewBasis(mapping.zw);
      return normalize(vec3(basis[0].z, basis[1].z, basis[2].z));
   #else
      return normalize(liveDirection);
   #endif
}

#endif
