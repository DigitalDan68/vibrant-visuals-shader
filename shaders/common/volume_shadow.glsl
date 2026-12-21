float vvMappedSunVisibility(vec3 world,float unmappedVisibility) {
#if defined ENABLE_SHADOWS && (defined OVERWORLD || defined THE_SIFT)
   vec3 uv = shadowScreenPosition(world - cameraPosition, shadowMapping);
   if (any(lessThanEqual(uv,vec3(0.0))) || any(greaterThanEqual(uv,vec3(1.0)))) return unmappedVisibility;
   float visibility=step(uv.z-0.0006*SHADOW_DEPTH_BIAS_SCALE,texture2D(shadowtex1,uv.xy).x);
   vec3 edge=min(uv,vec3(1.0)-uv);
   float coverage=smoothstep(0.0,0.04,min(edge.x,min(edge.y,edge.z)));
   return mix(unmappedVisibility,visibility,coverage);
#else
   return 0.0;
#endif
}
float vvSunVisibility(vec3 world) {
   // Existing outdoor/water callers retain their lit fallback at map edges.
   return vvMappedSunVisibility(world,1.0);
}
vec3 vvVolumetricShadowFootprint(vec3 worldStep) {
#if defined ENABLE_SHADOWS && (defined OVERWORLD || defined THE_SIFT)
   // Orthographic shadow projection with linear detail scaling. The projected
   // step is independent of the sample position, so compute it once per ray.
   vec3 halfStep = abs(shadowScreenDirection(worldStep, shadowMapping)) * 0.5;
   return max(halfStep,vec3(vec2(1.25/float(shadowMapResolution)),0.00002));
#else
   return vec3(0.0);
#endif
}

// X is measured visibility and Y is the weight of the caller's edge fallback.
vec2 volumeShadowVisibility(vec3 uv, vec3 footprint) {
#if defined ENABLE_SHADOWS && (defined OVERWORLD || defined THE_SIFT)
   if(any(lessThanEqual(uv,vec3(0.0))) || any(greaterThanEqual(uv,vec3(1.0)))) return vec2(0.0,1.0);
   float visibility=0.0;
   float fallback=0.0;
   for(int x=0;x<2;x++) for(int y=0;y<2;y++) {
      vec2 sampleUV=uv.xy+(vec2(float(x),float(y))*2.0-1.0)*footprint.xy*0.5;
      if(any(lessThanEqual(sampleUV,vec2(0.0))) || any(greaterThanEqual(sampleUV,vec2(1.0)))) {
         fallback+=0.25;
      } else {
         float blocker=texture2D(shadowtex1,sampleUV).x;
         visibility+=smoothstep(-footprint.z,footprint.z,blocker-uv.z+0.0006*SHADOW_DEPTH_BIAS_SCALE)*0.25;
      }
   }
   vec3 edge=min(uv,vec3(1.0)-uv);
   float coverage=smoothstep(0.0,0.04,min(edge.x,min(edge.y,edge.z)));
   return vec2(visibility*coverage,mix(1.0,fallback,coverage));
#else
   return vec2(0.0);
#endif
}

vec2 vvVolumetricSunVisibility(vec3 world, vec3 footprint) {
#if defined ENABLE_SHADOWS && (defined OVERWORLD || defined THE_SIFT)
   return volumeShadowVisibility(shadowScreenPosition(world - cameraPosition, shadowMapping), footprint);
#else
   return vec2(0.0, 1.0);
#endif
}
