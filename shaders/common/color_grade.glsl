// Sunset-only grading fades smoothly across the evening horizon crossing.
float vvSunsetWeight() {
#ifdef OVERWORLD
   float sunUp = normalize(view2eye(sunPosition)).y;
   return exp(-pow(sunUp/0.22,2.0))*smoothstep(9500.0,11000.0,float(worldTime))
          *(1.0-smoothstep(13500.0,15000.0,float(worldTime)))*(1.0-rainStrength);
#else
   return 0.0;
#endif
}
vec3 vvBloom(vec2 uv) {
   if (BLOOM_STRENGTH <= 0.0) return vec3(0.0);
   float bloomMultiplier = 1.0;
   vec3 glow = texture2D(colortex4, uv).rgb;
#ifdef OVERWORLD
   float sunUp = normalize(view2eye(sunPosition)).y;
   float dusk = exp(-pow(sunUp/0.18,2.0)) * smoothstep(9500.0,11000.0,float(worldTime))
              * (1.0-smoothstep(13500.0,15200.0,float(worldTime)));
   bloomMultiplier = mix(1.0,SUNSET_BLOOM_BOOST,dusk*(1.0-rainStrength));
   float time = float(worldTime);
   float dawn = max(smoothstep(22600.0, 23900.0, time), 1.0 - smoothstep(500.0, 2200.0, time));
   float glowLuma = luma(glow);
   if (dawn > 0.0 && glowLuma > 0.00001) {
      vec3 ray = normalize(screen2view(uv, 0.999));
      float nearSun = smoothstep(0.96, 0.995, dot(ray, normalize(sunPosition)));
      vec3 warm = glow * vec3(1.13, 1.03, 0.60);
      // Hue adjustment only. Keep the sunrise bloom budget unchanged.
      warm *= glowLuma / max(luma(warm), 0.00001);
      glow = mix(glow, warm, dawn * nearSun * (1.0 - rainStrength));
   }
#endif
   return glow * BLOOM_STRENGTH * bloomMultiplier;
}

vec3 vvToneMap(vec3 linearColor) {
   float exposure = EXPOSURE;
   float sunset = vvSunsetWeight();
   #ifdef AUTO_EXPOSURE
      // The preceding composite pass meters scene luminance and smooths it
      // through a persistent one-pixel HDR history buffer.
      float adapted = texture2D(colortex3, vec2(0.5)).r;
      float exposureCeiling = mix(EXPOSURE_MAX,min(EXPOSURE_MAX,1.1),sunset);
      exposure *= clamp(adapted, EXPOSURE_MIN, max(EXPOSURE_MIN, exposureCeiling));
   #endif
   vec3 sunsetGrade = mix(vec3(1.0),vec3(1.0,0.82,0.62),sunset);
   vec3 exposed = max(linearColor * sunsetGrade * exposure * mix(1.0,0.75,sunset), vec3(0.0));
   // Neutral shoulder preserves midtones and saturated material hues.
   exposed = labHighlightShoulder(exposed, 0.65);
   return pow(exposed, vec3(1.0 / 2.2));
}
