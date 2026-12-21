#ifdef TEMPORAL_SHADOW_CLAMP
#if SHADOW_UPDATE_TICKS == 0 && defined OVERWORLD && defined GBUFFERS_TERRAIN && !defined MOD_COLORWHEEL
#define TEMPORAL_SHADOW_HISTORY
uniform sampler2D colortex11;
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferPreviousProjection;
uniform vec3 previousCameraPosition;
uniform int frameCounter;

vec4 temporalShadowRecord = vec4(0.0);

// Store view-space depth and an octahedral normal. World-space positions
// would require 32-bit channels even in the near field.
vec2 shadowHistoryNormal(vec3 normal) {
   normal /= abs(normal.x) + abs(normal.y) + abs(normal.z);
   if (normal.z >= 0.0) return normal.xy;
   return (1.0 - abs(normal.yx)) * mix(vec2(-1.0), vec2(1.0), step(vec2(0.0), normal.xy));
}

vec2 temporalShadowState(vec2 coverage, vec3 feetPos, vec3 normal) {
   vec2 packedNormal = shadowHistoryNormal(normalize(normal));
   vec3 cell = floor((feetPos + cameraPositionFract) * 16.0);
   vec3 axis = abs(normal);
   vec2 tangentCell = axis.y >= max(axis.x, axis.z) ? cell.xz : (axis.x >= axis.z ? cell.yz : cell.xy);
   // Nearby screen pixels can belong to different block texels. Pack a
   // repeating two-axis ID with the state as an exact half-float integer.
   float cellId = dot(mod(tangentCell, 16.0), vec2(1.0, 16.0));
   float depth = max(-feet2view(feetPos).z, 0.001);
   vec2 state = step(vec2(0.5), coverage);
   // A rotating shadow map can rerasterize an entire edge texel in one frame.
   // A firm vote ends the history hold, even when the edge moves slowly.
   vec2 uncertain = step(vec2(0.15), coverage) * (1.0 - step(vec2(0.85), coverage));

   if (max(uncertain.x, uncertain.y) > 0.0 && frameCounter > 2) {
      vec3 cameraStep = cameraPosition - previousCameraPosition;
      vec4 oldView = gbufferPreviousModelView * vec4(feetPos + cameraStep, 1.0);
      vec4 oldClip = gbufferPreviousProjection * oldView;
      vec2 uv = oldClip.xy / oldClip.w * 0.5 + 0.5;
      if (dot(cameraStep, cameraStep) < 4.0 && oldClip.w > 0.0 &&
          all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0)))) {
         ivec2 size = textureSize(colortex11, 0);
         vec2 samplePos = uv * vec2(size) - 0.5;
         ivec2 base = ivec2(floor(samplePos));
         float oldDepth = -oldView.z;
         float pixelExtent = 2.0 * oldDepth / (abs(gbufferPreviousProjection[1].y) * float(size.y));
         float tolerance = max(0.012, oldDepth * 0.0006 + pixelExtent * 0.85);
         float bestDistance = 1e20;
         float previous = -1.0;
         for (int i = 0; i < 4; ++i) {
            ivec2 pixel = clamp(base + ivec2(i % 2, i / 2), ivec2(0), size - 1);
            vec4 history = texelFetch(colortex11, pixel, 0);
            float error = abs(history.r - oldDepth);
            vec2 offset = vec2(pixel) - samplePos;
            float distanceSquared = dot(offset, offset);
            if (history.r > 0.0 && floor(history.a * 0.25) == cellId &&
                error < tolerance && distanceSquared < bestDistance &&
                distance(history.gb, packedNormal) < 0.12) {
               bestDistance = distanceSquared;
               previous = mod(history.a, 4.0);
            }
         }
         // Keep the last binary decision only while the new depth estimate
         // is near the threshold. History never introduces intermediate alpha.
         if (previous >= 0.0) {
            if (uncertain.x > 0.0) state.x = step(0.5, previous);
            if (uncertain.y > 0.0 && previous >= 1.0) state.y = step(1.5, previous);
         }
      }
   }
   temporalShadowRecord = vec4(depth, packedNormal, 4.0 * cellId + state.x * (1.0 + state.y));
   return state;
}
#endif
#endif
