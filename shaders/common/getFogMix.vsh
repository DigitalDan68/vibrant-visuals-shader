#include "/common/dry_biome_fog.glsl"
uniform float fogEnd, fogStart;
uniform float blindness, darknessFactor;
uniform float near;
#ifndef BLOCK_FAR_DECLARED
uniform float far;
#define BLOCK_FAR_DECLARED
#endif
#ifdef DISTANT_HORIZONS
   uniform int dhRenderDistance;
#endif

float calcFogMix(vec3 feetPos, float fogStartMult, float rangeFar) {
   float len = length(feetPos);
   float dustFog = 0.0;
#ifdef OVERWORLD
   if (isEyeInWater == 0) dustFog = min(0.97,1.0-exp(-max(len-3.0,0.0)/18.0))*clamp(vvDryBiomeDust,0.0,1.0);
#endif
   #ifdef OVERWORLD
   if (isEyeInWater == 0) dustFog=max(dustFog,min(0.98,1.0-exp(-max(len-2.0,0.0)/12.0))*clamp(vvPaleGarden,0.0,1.0));
   #endif
   float cylinderLen = max(length(feetPos.xz), abs(feetPos.y));
   float density = FOG_DENSITY;
   #if COLOR_GRADING == 1 && defined HEIGHT_FOG && defined OVERWORLD && !defined GBUFFERS_SKYBASIC
      // Midpoint integration of altitude density, shared by vanilla and DH.
      float altitude = cameraPosition.y + 0.5 * feetPos.y;
      density *= clamp(exp(-(altitude - FOG_HEIGHT) / 48.0), 0.25, 1.5);
   #endif
   #ifdef OVERWORLD
      // Add a small amount of haze over a longer span, then ease into full
      // opacity at the render boundary. DH and native terrain use the same
      // haze scale, so crossing the chunk boundary does not reset the fog.
      float start = mix(0.20, 0.63, clamp(fogStartMult, 0.0, 1.0)) * far;
      float travel = max(0.0, cylinderLen - start) / max(far, 1.0);
      float atmosphere = 1.0 - exp(-density * travel * (0.85 + 1.5 * travel));
      float finishStart = rangeFar > far ? 0.86 * rangeFar : mix(start, rangeFar, 0.52);
      float horizon = smoothstep(finishStart, max(finishStart + 1.0, rangeFar), cylinderLen);
      return max(mix(atmosphere, 1.0, horizon), dustFog);
   #else
      float start = fogStartMult * (far - clamp(0.1 * far, 4.0, 64.0));
      if (rangeFar > far) {
         float atmosphere = min(0.97, 1.0 - exp(-0.8 * density * max(0.0, len - start) / max(far, 1.0)));
         return max(atmosphere, rescale(cylinderLen, 0.9 * rangeFar, rangeFar));
      }
      float distanceFog = rescale(cylinderLen, start, max(start + 1.0, rangeFar));
      return 1.0 - pow(max(1.0 - distanceFog, 0.0), density);
   #endif
}

float getFogMix(vec3 feetPos) {
   // Final applies status darkness uniformly to native terrain, DH, sky and bloom.
   // Do not also apply Minecraft's short-range black vertex fog/discard cutoff.
   if (isEyeInWater == 0 && (darknessFactor>0.0 || blindness>0.0)) return 0.0;
#ifdef GBUFFERS_CLOUDS
   // Clouds remain in air even when the camera is submerged. Preserve their
   // atmospheric distance fade instead of suppressing it for water fog.
   if (isEyeInWater == 1) {
#ifdef ENABLE_FOG
      float cloudFar = far;
#ifdef DISTANT_HORIZONS
      cloudFar = max(far,float(dhRenderDistance));
#endif
      return calcFogMix(feetPos,0.65,cloudFar);
#else
      return 0.0;
#endif
   }
#endif
   #ifdef WATER_VOLUMETRICS
      // Water scattering is evaluated once in final, using scene depth.
      if (isEyeInWater == 1 && WATER_FOG_DENSITY > 0.0) return 0.0;
   #endif
   float fogFar = far;
   #ifdef DISTANT_HORIZONS
      #ifdef OVERWORLD
         if (isEyeInWater == 0) fogFar = max(far, float(dhRenderDistance));
      #else
         if (fogEnd >= far && isEyeInWater == 0) fogFar = max(far, float(dhRenderDistance));
      #endif
   #endif
   #if defined VOXY && !defined GBUFFERS_SKYBASIC && !defined GBUFFERS_CLOUDS
      float far = 48000.0;
      float near = 16.0;
      fogFar = far;
   #endif

   #ifndef ENABLE_FOG
      #ifdef OVERWORLD
         if (isEyeInWater == 0) return 0.0;
      #endif
      if (fogEnd >= far) return 0.0;
   #endif

   #if MC_VERSION >= 11700
      if (fogEnd < far) {
         // a fog effect (like blindness) is active
         #if defined OVERWORLD || defined THE_NETHER || defined THE_END || defined THE_SIFT
            // The normal vanilla view fog can also end before far. Use the
            // environmental ramp only when the player is inside a medium.
            if (isEyeInWater > 0 || blindness > 0.0 || darknessFactor > 0.0)
               return rescale(length(feetPos), fogStart, max(fogStart + 0.001, fogEnd));
         #else
            return rescale(length(feetPos), fogStart, max(fogStart + 0.001, fogEnd));
         #endif
      }

      #if defined GBUFFERS_SKYBASIC
         return 0.0;
      #elif defined GBUFFERS_CLOUDS
         return clamp((length(feetPos) - far) * (near * 0.01), 0.0, 1.0);
      #else
         #ifdef DIMENSION_VOLUMETRICS
            #if COLOR_GRADING == 1 && VOLUMETRIC_SAMPLES > 0 && (defined THE_END || defined THE_SIFT)
               // Final ray marching supplies fog once, with scene-depth termination.
               // Environmental fog above still takes precedence.
               if (isEyeInWater == 0 && blindness <= 0.0 && darknessFactor <= 0.0 && DIMENSION_FOG_STRENGTH > 0.0)
                  return 0.0;
            #endif
         #endif
         #ifdef THE_SIFT
            #ifdef ENABLE_FOG
               float siftFog = 1.0 - exp(-max(length(feetPos)-16.0,0.0) * FOG_DENSITY / max(SIFT_FOG_DISTANCE*0.65,1.0));
               return min(siftFog,0.995);
            #else
               return 0.0;
            #endif
         #endif
         #ifdef THE_END
            #ifdef ENABLE_FOG
               float endFog = 1.0 - exp(-max(length(feetPos) - 24.0, 0.0)
                                 * FOG_DENSITY / max(END_FOG_DISTANCE * 0.6, 1.0));
               return min(endFog, 0.995);
            #else
               return 0.0;
            #endif
         #endif
         #ifdef THE_NETHER
            // Nether atmosphere starts nearby, independent of view/DH distance.
            // Retain biome fog color and avoid discarding fully obscured geometry.
            #ifdef ENABLE_FOG
               float distanceFog = 1.0 - exp(-max(length(feetPos) - 8.0, 0.0)
                                    * FOG_DENSITY / max(NETHER_FOG_DISTANCE * 0.28, 1.0));
               return min(distanceFog, 0.995);
            #else
               return 0.0;
            #endif
         #endif
         #ifdef OVERWORLD
            float time = float(worldTime);
            float dusk = smoothstep(9800.0, 12000.0, time) * (1.0 - smoothstep(13000.0, 15500.0, time));
            float dawn = max(smoothstep(21600.0, 23800.0, time), 1.0 - smoothstep(0.0, 2200.0, time));
            float x = mix(OVERWORLD_FOG_MAX, min(OVERWORLD_FOG_MIN, OVERWORLD_FOG_MAX), max(dawn, dusk));
            x = min(x, 1.0 - rainStrength);
         #else
            float x = 1.0;
         #endif

         return calcFogMix(feetPos, x, fogFar);
      #endif
   #else
      gl_FogFragCoord = length(feetPos);

      return (isEyeInWater > 0) ? 1.0 - exp(-gl_FogFragCoord * gl_Fog.density)
                                : clamp((gl_FogFragCoord - gl_Fog.start) * gl_Fog.scale, 0.0, 1.0);
   #endif
}
