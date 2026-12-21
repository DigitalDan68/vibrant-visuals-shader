float vvAmbientOcclusion(vec2 uv, vec3 pos, vec3 planeNormal) {
   float occlusion = 0.0;
   #if SSAO_SAMPLES > 0
      int aoSamples = SSAO_SAMPLES;
      vec2 radius = vec2(1.0 / viewWidth, 1.0 / viewHeight) * clamp(240.0 / max(-pos.z, 1.0), 1.5, 16.0);
      for (int i = 0; i < aoSamples; i++) {
         float angle = float(i) * 6.2831853 / float(aoSamples);
         vec2 sampleUV = clamp(uv + vec2(cos(angle), sin(angle)) * radius, 0.0, 1.0);
         vec3 other = vvOpaquePosition(sampleUV);
         vec3 delta = other - pos;
         float distanceToSample = length(delta);
         float hemisphere = smoothstep(0.05, 0.3, dot(planeNormal, delta / max(distanceToSample, 0.00001)));
         occlusion += hemisphere * smoothstep(0.06, 0.35, other.z - pos.z)
                    * (1.0 - smoothstep(0.4, 1.5, distanceToSample));
      }
      occlusion /= float(aoSamples);
   #endif
   return 1.0 - SSAO_STRENGTH * occlusion;
}
