#include "/shader.h"
#include "/common/math.glsl"
#include "/common/transformations.glsl"
#include "/common/labpbr.glsl"

uniform int isEyeInWater;
uniform int moonPhase;
uniform vec3 moonPosition;
uniform sampler2D colortex0;
uniform sampler2D colortex12;
uniform sampler2D colortex3;
uniform sampler2D colortex5;
uniform sampler2D colortex6;
uniform sampler2D colortex7;
uniform sampler2D colortex8;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform sampler2D waterWaveTex;
varying vec2 texUV;

#if HAND_DYNAMIC_LIGHTING >= 0 && !defined LAMB_DYNAMIC_LIGHTS
   uniform usampler2D enchantedHeldSampler;
   uniform int heldItemId;
   uniform int heldItemId2;
#endif

#include "/common/scene_effects.glsl"
#include "/common/nether_fog.glsl"
#include "/common/resolve_surface.glsl"
#include "/common/screen_reflection.glsl"
#include "/common/water_surface.glsl"

vec3 resolveSolidReflection(vec3 scene, VisibleSurface surface) {
   float reflectivity = surface.glass ? GLASS_REFLECTION_STRENGTH : surface.material.x;
   bool legacyReflector = abs(surface.material.z - 0.5) < 0.01;
   if (REFLECTIONS <= 0 || reflectivity <= MIN_REFLECTIVITY
       || !(legacyReflector || surface.glass || surface.pbr)) return scene;

   vec3 normal = screen2ndc(texture2D(colortex6, texUV).xyz);
   if (legacyReflector || surface.glass) {
      vec3 feet = view2feet(surface.position);
      float grid = stepify(mix(1.0 / 512.0, 1.0 / 64.0, min(1.0, length(feet) / 16.0)), 1.0 / 512.0);
      normal += surface.material.y * random3(stepify(feet2world(feet), grid));
   }
   normal = normalize(eye2view(normal));
   vec3 viewRay = normalize(surface.position);
   ReflectionHit hit = traceReflection(surface.position, normal, surface.glass, false);
   vec3 reflected = vec3(0.0);
   if (hit.weight > 0.0) reflected = displayToLinear(texture2D(colortex0, hit.uv).rgb);
   #if defined SKY_REFLECTIONS && (defined OVERWORLD || defined THE_SIFT)
      if (surface.glass) {
         reflected = mix(reflectedSky(reflect(viewRay, normal), surface.position), reflected, hit.weight);
         hit.weight = 1.0;
      }
   #endif
   float weight = clamp(hit.weight * reflectivity * 0.1 * REFLECTIONS, 0.0, 1.0);
   float cosine = max(-dot(normal, viewRay), 0.0);
   if (surface.pbr) {
      vec3 fresnel = labFresnel(texture2D(colortex5, texUV).rgb, cosine);
      fresnel = clamp(fresnel * LABPBR_SPECULAR_STRENGTH, 0.0, 1.0);
      return mix(scene, scene * (1.0 - fresnel) + reflected * fresnel, weight);
   }
   float grazing = 1.0 - cosine;
   float fresnel = surface.glass ? 0.04 + 0.96 * pow(grazing, 5.0) : grazing;
   return mix(scene, reflected, weight * fresnel);
}

vec3 heldIrradiance(VisibleSurface surface) {
   #if HAND_DYNAMIC_LIGHTING >= 0 && !defined LAMB_DYNAMIC_LIGHTS
      if (surface.hand || surface.sky || surface.depthlessOverlay) return vec3(0.0);
      bool enchanted = texelFetch(enchantedHeldSampler, ivec2(0), 0).r != 0u;
      bool redstone = heldItemId == 42013 || heldItemId2 == 42013;
      if (!enchanted && !redstone) return vec3(0.0);
      float distance = length(surface.water ? surface.opaquePosition : surface.position);
      vec2 attenuation = max(vec2(0.0), 1.0 - distance / vec2(6.0, 8.0));
      attenuation *= attenuation;
      vec3 irradiance = vec3(0.0);
      if (enchanted) irradiance += vec3(0.10, 0.035, 0.18) * attenuation.x;
      if (redstone) irradiance += vec3(0.4, 0.006, 0.002) * attenuation.y;
      return max(surface.receiver.rgb, vec3(0.0)) * irradiance;
   #else
      return vec3(0.0);
   #endif
}

vec3 applyCaustics(vec3 scene, VisibleSurface surface, vec3 bedNormal) {
   #ifdef OVERWORLD
      if (WATER_CAUSTICS <= 0.0 || surface.hand || surface.opaqueDepth >= 1.0
          || surface.receiver.a < 0.0 || (!surface.water && isEyeInWater != 1)) return scene;
      vec3 bed = view2feet(surface.opaquePosition);
      float upward = smoothstep(0.95, 0.995, bedNormal.y);
      if (upward <= 0.0) return scene;
      float thickness = length(surface.opaquePosition);
      if (isEyeInWater == 0) thickness -= length(surface.position);
      float daylight = smoothstep(-0.02, 0.15, normalize(view2eye(sunPosition)).y);
      vec3 world = feet2world(bed);
      float light = upward * vvSunVisibility(world);
      return scene + min(scene * 0.8 + vec3(0.012), vec3(0.12, 0.16, 0.14))
           * vvCausticPattern(world) * WATER_CAUSTICS * vvCausticSunColor()
           * daylight * light * exp(-clamp(thickness, 0.0, 48.0) * 0.14) * (1.0 - rainStrength);
   #else
      return scene;
   #endif
}

vec3 resolveAir(vec3 scene, VisibleSurface surface) {
   if (surface.hand || surface.depthlessOverlay || isEyeInWater != 0) return scene;
   vec3 position = surface.water ? surface.position : surface.opaquePosition;
   #ifdef OVERWORLD
      scene = vvVolumetrics(scene, position);
      if (vvPaleGarden > 0.001) {
         float opacity = min(0.98, 1.0 - exp(-max(length(position) - 2.0, 0.0) / 12.0));
         vec3 paleFog = vvBiomeAtmosphereColor(mix(fogColor, skyColor, 0.35), 0.0);
         scene = mix(scene, displayToLinear(paleFog), opacity * clamp(vvPaleGarden, 0.0, 1.0));
      }
      if (surface.water && vvDryBiomeDust > 0.001) {
         float opacity = min(0.97, 1.0 - exp(-max(length(position) - 3.0, 0.0) / 18.0));
         scene = mix(scene, displayToLinear(vvDryBiomeFogColor(mix(fogColor, skyColor, 0.35))),
                     opacity * clamp(vvDryBiomeDust, 0.0, 1.0));
      }
   #elif defined THE_SIFT
      if (!surface.sky) scene = vvDimensionFog(scene, surface.position) + vvSiftAtmosphere(surface.position);
   #else
      scene = vvDimensionFog(scene, surface.position);
   #endif
   return scene;
}

float statusVisibility(VisibleSurface surface) {
   float strength = clamp(max(darknessFactor, blindness), 0.0, 1.0);
   if (strength <= 0.0) return 1.0;
   if (surface.hand) return 1.0 - 0.2 * strength;
   float fog = 1.0 - exp(-max(length(surface.position) - 2.0, 0.0) * 0.45);
   if (darknessFactor >= blindness) fog = 0.18 + 0.82 * fog;
   return 1.0 - strength * fog;
}

void main() {
   VisibleSurface surface = readVisibleSurface(texUV);
   vec4 color = texture2D(colortex0, texUV);
   vec3 scene = displayToLinear(color.rgb);
   #ifdef THE_NETHER
      if (surface.sky && isEyeInWater == 0) scene = displayToLinear(netherBiomeFogColor(color.rgb));
   #endif
   #ifdef ENABLE_SKY
      if (surface.sky) {
         #ifdef THE_END
            scene = vvEndSky(normalize(view2eye(surface.position)));
         #elif defined THE_SIFT
            scene = vvSiftSky(normalize(view2eye(surface.position)));
         #endif
      }
   #endif

   // Derivatives are evaluated before material-dependent branches so every
   // lane has consistent inputs at water, cutout and sky boundaries.
   vec3 bed = view2feet(surface.opaquePosition);
   vec3 planeNormal = cross(dFdx(bed), dFdy(bed));
   planeNormal *= inversesqrt(max(dot(planeNormal, planeNormal), 1e-12));
   if (dot(planeNormal, -bed) < 0.0) planeNormal = -planeNormal;

   WaterSurface water = WaterSurface(vec3(0.0), vec3(0.0), 0.0, texUV, 0.0);
   if (surface.water && !surface.hand) water = resolveWaterSurface(surface, scene);
   else scene = resolveSolidReflection(scene, surface);
   scene += heldIrradiance(surface);

   #if COLOR_GRADING == 1
      #if SSAO_SAMPLES > 0
         if (!surface.hand && surface.opaqueDepth < 1.0 && abs(surface.depth - surface.opaqueDepth) < 0.00001)
            scene *= vvAmbientOcclusion(texUV, surface.opaquePosition, eye2view(planeNormal));
      #endif
      scene = applyCaustics(scene, surface, planeNormal);
   #endif

   if (!surface.hand && (surface.water || isEyeInWater == 1)) {
      vec3 waterStart = isEyeInWater == 1 ? vec3(0.0) : surface.position;
      vec3 waterEnd = isEyeInWater == 1 ? surface.position : surface.opaquePosition;
      #if defined OVERWORLD && COLOR_GRADING == 1
         if (isEyeInWater == 1 && surface.water && surface.depth < 1.0)
            scene = vvVolumetricsBetween(scene, surface.position, surface.opaquePosition);
      #endif
      scene = vvWaterFog(scene, waterStart, waterEnd);
   }
   if (surface.water && !surface.hand) {
      if (isEyeInWater == 0) scene = vvWaterSurfaceTint(scene);
      scene = mix(scene, water.reflection, water.reflectionWeight);
      #ifdef OVERWORLD
         if (isEyeInWater == 0) {
            float sunny = vvSunVisibility(feet2world(view2feet(surface.position)));
            if (!surface.distantWater) {
               float daylight = smoothstep(0.0, 0.12, normalize(view2eye(sunPosition)).y);
               float direct = sunny * daylight * (1.0 - rainStrength);
               scene *= 1.0 - 0.25 * surface.material.y * (1.0 - 0.65 * direct) * WATER_TEXTURE_OVERLAY;
            }
            scene += waterGlint(surface, water, sunny);
         }
      #endif
   }

   #if COLOR_GRADING == 1
      scene = resolveAir(scene, surface);
      if (surface.water && isEyeInWater == 1)
         scene += vvBloom(water.bloomUV) * water.bloomTransmission;
      else {
         #ifdef THE_SIFT
            scene += vvBloom(texUV) * SIFT_GLOW;
         #else
            scene += vvBloom(texUV);
         #endif
      }
      color.rgb = vvToneMap(scene);
      #ifdef THE_SIFT
         float shade = 1.0 - smoothstep(0.12, 0.65, luma(color.rgb));
         color.rgb *= mix(vec3(1.035, 1.015, 0.97), vec3(0.96, 1.035, 1.02), shade);
      #endif
      color.rgb = labHighlightShoulder(max(mix(vec3(luma(color.rgb)), color.rgb, 1.08), vec3(0.0)), 0.95);
   #else
      color.rgb = linearToDisplay(surface.water ? labHighlightShoulder(scene, 0.65) : scene);
   #endif
   color.rgb *= statusVisibility(surface);
   gl_FragData[0] = color;
}
