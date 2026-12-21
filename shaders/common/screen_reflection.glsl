struct ReflectionHit {
   vec2 uv;
   vec3 position;
   float weight;
};

float reflectionSceneZ(vec2 uv, bool opaqueOnly) {
   float depth = opaqueOnly ? texture2D(depthtex1, uv).r : texture2D(depthtex0, uv).r;
   if (depth < 1.0) return screen2view(uv, depth).z;
   #ifdef DISTANT_HORIZONS
      float lodDepth = opaqueOnly ? texture2D(dhDepthTex1, uv).r : texture2D(dhDepthTex0, uv).r;
      if (lodDepth < 1.0) return distantViewPosition(uv, lodDepth).z;
   #endif
   return -1e10;
}

vec2 reflectionUV(vec4 origin, vec4 direction, float travel) {
   vec4 clip = origin + direction * travel;
   return clip.xy * (0.5 / clip.w) + 0.5;
}

ReflectionHit traceReflection(vec3 origin, vec3 normal, bool opaqueOnly, bool underwater) {
   ReflectionHit miss = ReflectionHit(vec2(0.0), origin, 0.0);
   vec3 ray = reflect(normalize(origin), normal);
   if (ray.z >= -0.005) return miss;

   vec4 clipOrigin = view2clip(origin);
   vec4 clipRay = gbufferProjection * vec4(ray, 0.0);
   float nearTravel = 0.0;
   float travel = 0.2;
   for (int i = 0; i < SSR_MAX_STEPS; ++i) {
      vec2 uv = reflectionUV(clipOrigin, clipRay, travel);
      if (any(lessThanEqual(uv, vec2(0.0))) || any(greaterThanEqual(uv, vec2(1.0)))) break;
      float sceneZ = reflectionSceneZ(uv, opaqueOnly);
      float gap = origin.z + ray.z * travel - sceneZ;
      if (gap < 0.0) {
         float farTravel = travel;
         for (int j = 0; j < SSR_BINARY_STEPS; ++j) {
            float mid = (nearTravel + farTravel) * 0.5;
            uv = reflectionUV(clipOrigin, clipRay, mid);
            if (origin.z + ray.z * mid > reflectionSceneZ(uv, opaqueOnly)) nearTravel = mid;
            else farTravel = mid;
         }
         uv = reflectionUV(clipOrigin, clipRay, farTravel);
         vec3 hit = origin + ray * farTravel;
         float error = abs(hit.z - reflectionSceneZ(uv, opaqueOnly));
         float thickness = underwater ? 0.2 : clamp(0.15 + 0.002 * abs(hit.z), 0.15, 1.0);
         if (farTravel < 0.1 || error >= thickness * 2.0) return miss;

         vec2 border = min(uv, 1.0 - uv);
         float edgeWeight = smoothstep(0.0, 0.10, min(border.x, border.y));
         float angleWeight = smoothstep(0.005, 0.15, -ray.z);
         float weight = edgeWeight * angleWeight * (1.0 - smoothstep(thickness * 0.15, thickness * 2.0, error));
         return ReflectionHit(uv, hit, weight);
      }
      nearTravel = travel;
      // A sky sample does not cap the ray if distant terrain is still in view.
      float stepDistance = sceneZ < -1e9 ? 2.0 : max(gap, 0.0);
      travel += underwater ? max(0.25, stepDistance * 0.12)
                           : clamp(SSR_STEP_SIZE * stepDistance / -ray.z, 0.5, 24.0);
   }
   return miss;
}
