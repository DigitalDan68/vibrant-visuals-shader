#include "/common/upper_clouds.glsl"

struct WaterSurface {
   vec3 normal;
   vec3 reflection;
   float reflectionWeight;
   vec2 bloomUV;
   float bloomTransmission;
};

vec3 displayToLinear(vec3 color) {
   return pow(max(color, vec3(0.0)), vec3(2.2));
}

vec3 linearToDisplay(vec3 color) {
   return pow(max(color, vec3(0.0)), vec3(1.0 / 2.2));
}

vec3 reflectedSky(vec3 viewDirection, vec3 viewOrigin) {
   vec3 sky = vvBiomeAtmosphereColor(skyColor, 1.0);
   vec3 fog = vvBiomeAtmosphereColor(fogColor, 0.0);
   #ifdef OVERWORLD
      vec3 dust = vvDryBiomeFogColor(mix(fogColor, skyColor, 0.35));
      float dustWeight = clamp(vvDryBiomeDust, 0.0, 1.0) * 0.97;
      sky = mix(sky, dust, dustWeight);
      fog = mix(fog, dust, dustWeight);
   #endif
   vec3 skyLight = labSkyEnvironment(view2eye(viewDirection), 0.05, sky, fog);
   #if defined OVERWORLD && defined ENABLE_SKY && UPPER_CLOUD_LAYERS > 0
      float daylight = smoothstep(-0.12, 0.19, normalize(view2eye(sunPosition)).y);
      vec4 upperClouds = upperCloudLayers(feet2world(view2feet(viewOrigin)), view2eye(viewDirection),
                                        sky, daylight, rainStrength, frameTimeCounter, upperCloudRange);
      if (upperClouds.a > 0.0)
         skyLight = mix(skyLight, displayToLinear(upperClouds.rgb / upperClouds.a), upperClouds.a);
   #endif
   return skyLight;
}

vec3 waterNormal(vec3 worldNormal, vec3 worldPosition) {
   if (abs(worldNormal.y) <= 0.9) return normalize(eye2view(worldNormal));
   // Mojang's water normal sheet is tiled once per block and advances at 10 Hz.
   ivec2 size = textureSize(waterWaveTex, 0);
   int frame = int(mod(floor(frameTimeCounter * 10.0), float(max(size.y / size.x, 1))));
   ivec2 pixel = ivec2(floor(fract(worldPosition.xz) * float(size.x)));
   pixel.y += frame * size.x;
   vec3 wave = texelFetch(waterWaveTex, pixel, 0).rgb * 2.0 - 1.0;
   wave.xy *= isEyeInWater == 0 ? 2.5 : 1.0;
   return normalize(eye2view(vec3(wave.x, wave.z, -wave.y)));
}

float waterToAirFresnel(float cosine) {
   const float eta = 1.333;
   float transmittedSin2 = eta * eta * (1.0 - cosine * cosine);
   if (transmittedSin2 >= 1.0) return 1.0;
   float transmittedCos = sqrt(1.0 - transmittedSin2);
   float rs = (eta * cosine - transmittedCos) / max(eta * cosine + transmittedCos, 0.00001);
   float rp = (cosine - eta * transmittedCos) / max(cosine + eta * transmittedCos, 0.00001);
   return 0.5 * (rs * rs + rp * rp);
}

vec3 refractedAir(vec3 direction, vec3 origin, vec3 fallback, inout WaterSurface water) {
   #if defined OVERWORLD || defined THE_SIFT
      fallback = reflectedSky(direction, origin);
   #endif
   if (direction.z >= -0.001) return fallback;
   vec2 offset = (view2screen(direction * 1024.0).xy - 0.5) * 2.0;
   vec2 uv = vec2(0.5, 0.64) + offset * inversesqrt(1.0 + offset * offset) * vec2(0.30, 0.24);
   vec4 captured = texture2D(colortex8, uv);
   // The capture alpha marks valid pre-water color. It permits smooth
   // filtering along the outline of the hand and never contains its pixels.
   if (captured.a < 0.05) return fallback;
   water.bloomUV = uv;
   water.bloomTransmission = captured.a;
   return mix(fallback, displayToLinear(captured.rgb / captured.a), captured.a);
}

WaterSurface resolveWaterSurface(VisibleSurface surface, inout vec3 scene) {
   vec3 geometryNormal = screen2ndc(texture2D(colortex6, texUV).xyz);
   vec3 worldPosition = feet2world(view2feet(surface.position));
   vec3 normal = waterNormal(geometryNormal, worldPosition);
   vec3 viewRay = normalize(surface.position);
   vec3 reflectedDirection = reflect(viewRay, normal);
   WaterSurface water = WaterSurface(normal, vec3(0.0), 0.0, texUV, 0.0);
   float cosine = clamp(abs(dot(normal, viewRay)), 0.0, 1.0);
   if (isEyeInWater == 1) {
      if (dot(normal, viewRay) > 0.0) normal = -normal;
      vec3 transmittedRay = refract(viewRay, normal, 1.333);
      float fresnel = waterToAirFresnel(cosine);
      if (dot(transmittedRay, transmittedRay) > 0.00001)
         scene = refractedAir(transmittedRay, surface.position, scene, water);
      water.bloomTransmission *= 1.0 - fresnel;

      vec3 medium = waterScatteringCoefficients() / max(waterTintExtinction(fogColor), vec3(0.00001));
      float surfaceLight = mix(0.12, 1.0, clamp(float(eyeBrightnessSmooth.y) / 240.0, 0.0, 1.0));
      water.reflection = medium * (0.14 * surfaceLight);
      #if defined OVERWORLD || defined THE_SIFT
         water.reflection = medium * (0.18 * surfaceLight / max(max(medium.r, max(medium.g, medium.b)), 0.00001));
      #endif
      #ifdef WATER_SCENE_REFLECTIONS
         if (REFLECTIONS > 0 && !surface.distantWater && fresnel > 0.001) {
            ReflectionHit hit = traceReflection(surface.position, normal, true, true);
            if (hit.weight > 0.0 && view2feet(hit.position).y < view2feet(surface.position).y - 0.1) {
               vec3 bed = max(texture2D(colortex12, hit.uv).rgb, vec3(0.0));
               float bedLight = mix(0.18, 0.65, clamp(float(eyeBrightnessSmooth.y) / 240.0, 0.0, 1.0));
               bed *= bedLight * exp(-waterTintExtinction(fogColor) * distance(hit.position, surface.position) * 0.5);
               water.reflection = mix(water.reflection, bed, hit.weight * 0.12);
            }
         }
      #endif
      water.reflectionWeight = fresnel;
      return water;
   }

   if (REFLECTIONS <= 0) return water;
   float confidence = 0.0;
   #if defined SKY_REFLECTIONS && (defined OVERWORLD || defined THE_SIFT)
      water.reflection = reflectedSky(reflectedDirection, surface.position);
      float sky = clamp((texture2D(colortex2, texUV).a - 0.6) / 0.4, 0.0, 1.0);
      confidence = smoothstep(0.25, 0.9, sky);
   #endif
   #ifdef WATER_SCENE_REFLECTIONS
      if (!surface.distantWater) {
         ReflectionHit hit = traceReflection(surface.position, normal, true, false);
         if (hit.weight > 0.0) {
            vec3 sceneHit = displayToLinear(texture2D(colortex0, hit.uv).rgb);
            float skyWeight = confidence * (1.0 - hit.weight);
            confidence = skyWeight + hit.weight;
            water.reflection = (water.reflection * skyWeight + sceneHit * hit.weight) / confidence;
         }
      }
   #endif
   float grazing = 1.0 - cosine;
   float fresnel = mix(0.02 + 0.98 * pow(grazing, 5.0), 0.04 + 0.96 * pow(grazing, 3.0),
                       smoothstep(0.65, 0.95, geometryNormal.y));
   water.reflectionWeight = clamp(confidence * fresnel * surface.material.x * 0.030 * REFLECTIONS, 0.0, 0.30);
   return water;
}

vec3 waterGlint(VisibleSurface surface, WaterSurface water, float visibility) {
   #ifdef OVERWORLD
      float strength = WATER_GLINT_BRIGHTNESS * clamp(float(WATER_MIN_GLINT) * 0.1, 0.0, 1.0)
                     * (1.0 - rainStrength) * visibility;
      if (strength <= 0.0) return vec3(0.0);
      float daylight = smoothstep(0.0, 0.12, normalize(view2eye(sunPosition)).y);
      float moonUp = smoothstep(0.0, 0.12, normalize(view2eye(moonPosition)).y);
      float moonlight = moonUp * (1.0 - daylight) * (1.0 - min(float(moonPhase), 8.0 - float(moonPhase)) / 4.0);
      vec3 viewRay = normalize(surface.position);
      vec3 reflected = reflect(viewRay, water.normal);
      vec3 highlight = vec3(0.0);
      for (int light = 0; light < 2; ++light) {
         float weight = light == 0 ? daylight * WATER_SUN_GLINT : moonlight * WATER_MOON_GLINT;
         if (weight <= 0.0) continue;
         vec3 direction = normalize(light == 0 ? sunPosition : moonPosition);
         vec3 tint = light == 0 ? mix(vec3(1.0, 0.62, 0.35), vec3(1.0, 0.95, 0.85), daylight)
                               : MOON_COLOR / max(max(MOON_COLOR.r, max(MOON_COLOR.g, MOON_COLOR.b)), 0.001);
         float alignment = max(dot(reflected, direction), 0.0);
         vec3 lobe = vec3(3.0 * pow(alignment, 1024.0) + 0.15 * pow(alignment, 128.0))
                   + labSpecular(water.normal, -viewRay, direction, vec3(0.02), 0.04)
                   + 0.12 * labSpecular(water.normal, -viewRay, direction, vec3(0.02), 0.12);
         highlight += lobe * tint * weight;
      }
      float sky = clamp((texture2D(colortex2, texUV).a - 0.6) / 0.4, 0.0, 1.0);
      float pattern = surface.distantWater ? 1.0 : surface.material.y;
      return highlight * strength * smoothstep(0.25, 0.9, sky) * mix(1.0, pattern, WATER_TEXTURE_OVERLAY);
   #else
      return vec3(0.0);
   #endif
}
