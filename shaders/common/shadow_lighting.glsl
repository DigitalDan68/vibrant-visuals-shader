uniform sampler2D shadowtex0;
uniform sampler2D shadowtex1;
uniform sampler2D shadowcolor0;
uniform vec3 cameraPositionFract;
flat varying vec4 shadowMapping;

#include "/common/shadow_projection.glsl"
#include "/common/cloudShadows.glsl"
#include "/common/temporal_shadow.glsl"

struct DirectionalShadow {
   float visibility;
   vec3 tint;
};

struct ShadowCoverage {
   float lit;
   float glass;
   vec3 tint;
};

vec3 pixelShadowReceiver(vec3 feetPos, vec3 normal) {
   // Align the two surface axes to Minecraft's 16 texels per block. Use a
   // camera-relative coordinate so distant world positions keep their precision.
   vec3 offset = (0.5 - fract((feetPos + cameraPositionFract) * 16.0)) * (1.0 / 16.0);
   vec3 axis = abs(normal);
   // Solve the remaining axis on the actual receiver plane. Snapping into
   // the block would cause acne or shift the edge when the camera moves.
   if (axis.y >= max(axis.x, axis.z)) offset.y = -dot(normal.xz, offset.xz) / normal.y;
   else if (axis.x >= axis.z) offset.x = -dot(normal.yz, offset.yz) / normal.x;
   else offset.z = -dot(normal.xy, offset.xy) / normal.z;
   return feetPos + offset;
}

ShadowCoverage shadowCoverage(vec3 uv, vec2 gradient, float bias, float depthPerBlock, bool refineEdge) {
   vec2 pixel = uv.xy / shadowTexelSize - 0.5;
   ivec2 first = ivec2(floor(pixel));
   vec2 fraction = fract(pixel);
   ShadowCoverage coverage = ShadowCoverage(0.0, 0.0, vec3(1.0));
   float bestGlassWeight = 0.0;
   int radius = refineEdge ? 2 : 1;
   float normalization = refineEdge ? 1.0 / 16.0 : 1.0;

   for (int y = 1 - radius; y <= radius; ++y) {
      for (int x = 1 - radius; x <= radius; ++x) {
         ivec2 offset = ivec2(x, y);
         ivec2 texel = clamp(first + offset, ivec2(0), ivec2(shadowMapResolution - 1));
         vec2 weights = float(radius) - abs(vec2(offset) - fraction);
         float weight = weights.x * weights.y * normalization;
         vec2 delta = (vec2(texel) + 0.5) * shadowTexelSize - uv.xy;
         float planeDepth = uv.z + clamp(dot(gradient, delta), -0.25 * depthPerBlock, 0.25 * depthPerBlock);
         float receiver = planeDepth - bias;
         float front = texelFetch(shadowtex0, texel, 0).r;
         float opaque = texelFetch(shadowtex1, texel, 0).r;
         vec4 glass = texelFetch(shadowcolor0, texel, 0);
         bool glassCaster = glass.a > 0.5;
         float lit = step(receiver, glassCaster ? opaque : min(front, opaque));
         coverage.lit += lit * weight;
         if (glassCaster && receiver > front && lit > 0.0) {
            coverage.glass += weight;
            #ifdef COLORED_GLASS_SHADOWS
               if (weight > bestGlassWeight) {
                  bestGlassWeight = weight;
                  coverage.tint = glass.rgb / max(max(glass.r, max(glass.g, glass.b)), 0.001);
               }
            #endif
         }
      }
   }
   return coverage;
}

DirectionalShadow surfaceShadow(vec3 feetPos, vec3 normal) {
   DirectionalShadow result = DirectionalShadow(1.0, vec3(1.0));
   float distanceSquared = dot(feetPos, feetPos);
   if (distanceSquared >= SHADOW_MAX_DIST_SQUARED) return result;

   vec3 unitNormal = dot(normal, normal) > 0.00001 ? normalize(normal) : vec3(0.0, 1.0, 0.0);
   vec3 uv = shadowScreenPosition(pixelShadowReceiver(feetPos, unitNormal), shadowMapping);
   if (any(lessThanEqual(uv, vec3(0.0))) || any(greaterThanEqual(uv, vec3(1.0)))) return result;

   vec3 lightNormal = shadowViewBasis(shadowMapping.zw) * unitNormal;
   vec2 gradient = vec2(0.0);
   if (abs(lightNormal.z) > 0.001) {
      gradient = -lightNormal.xy / lightNormal.z * shadowProjection[2].z
                 / (vec2(shadowProjection[0].x, shadowProjection[1].y) * shadowDetailScale);
   }
   float depthPerBlock = 1.0 / (shadowFarPlane - shadowNearPlane);
   // Receiver-plane correction already handles the slope between taps.
   // Keep the remaining bias small enough to preserve fence and wall contacts.
   float bias = (0.025 + 0.065 * (1.0 - abs(lightNormal.z))) * depthPerBlock;
   ShadowCoverage coverage = shadowCoverage(uv, gradient, bias, depthPerBlock, false);
   float glassFraction = coverage.glass / max(coverage.lit, 0.001);
   #if SHADOW_UPDATE_TICKS == 0 || !defined OVERWORLD
      // A continuously rotating map benefits from extra edge samples. A held
      // map uses its local vote so thin geometry keeps its silhouette.
      if ((coverage.lit > 0.05 && coverage.lit < 0.95) || (glassFraction > 0.05 && glassFraction < 0.95)) {
         coverage = shadowCoverage(uv, gradient, bias, depthPerBlock, true);
         glassFraction = coverage.glass / max(coverage.lit, 0.001);
      }
   #endif

   // Use the depth taps to decide coverage. Each surface texel resolves
   // to a single state, so there is no spatial penumbra or temporal blend.
   vec2 state = step(vec2(0.5), vec2(coverage.lit, glassFraction));
   #ifdef TEMPORAL_SHADOW_HISTORY
      state = temporalShadowState(vec2(coverage.lit, glassFraction), feetPos, unitNormal);
   #endif
   float visibility = state.x;
   if (state.y > 0.5) {
      visibility *= 0.7;
      #ifdef COLORED_GLASS_SHADOWS
         result.tint = coverage.tint;
      #endif
   }
   float fade = smoothstep(0.64 * SHADOW_MAX_DIST_SQUARED, SHADOW_MAX_DIST_SQUARED, distanceSquared);
   result.visibility = mix(visibility, 1.0, fade);
   result.tint = mix(result.tint, vec3(1.0), fade);
   return result;
}

DirectionalShadow directionalShadow(float skyLight, vec3 feetPos, vec3 normal, bool receivesSun) {
   float sky = rescale(skyLight, 0.3137, 0.6235);
   DirectionalShadow result = DirectionalShadow(sky, vec3(1.0));
   if (sky <= 0.0) return result;
   #ifdef GBUFFERS_HAND
      result.visibility *= 0.5;
   #else
      if (receivesSun) {
         result = surfaceShadow(feetPos, normal);
         result.visibility *= sky;
      }
   #endif
   #if defined CLOUD_SHADOWS && defined OVERWORLD
      result.visibility *= cloudTransmission(feetPos);
   #endif
   return result;
}
