#include "/shader.h"

uniform float screenBrightness;
uniform int entityId;
#if defined GBUFFERS_ENTITIES_OPAQUE || defined GBUFFERS_ENTITIES_TRANSLUCENT
uniform int currentRenderedItemId;
#endif
#ifdef GBUFFERS_HAND
   uniform vec3 sunPosition;
#endif
uniform ivec2 eyeBrightnessSmooth;
uniform sampler2D gtexture;
uniform sampler2D lightmap;
#include "/common/animated_emission.glsl"
#if defined GBUFFERS_HAND && HAND_DYNAMIC_LIGHTING >= 0 && !defined LAMB_DYNAMIC_LIGHTS
layout(r32ui) uniform uimage2D enchantedHeldImage;
#endif
#if (defined GBUFFERS_TERRAIN || defined GBUFFERS_ENTITIES_OPAQUE || defined GBUFFERS_ENTITIES_TRANSLUCENT || defined GBUFFERS_HAND) && !defined MOD_COLORWHEEL
   flat varying float integratedId;
   flat varying float cutCopperSurface;
   varying vec3 pbrNormal;
   varying vec4 pbrTangent;
   flat varying float pbrIsThin;
   #ifdef ENABLE_SHADOWS
      varying float pbrDiffuseScale;
   #endif
#endif

#if (defined GBUFFERS_TERRAIN || defined GBUFFERS_ENTITIES_OPAQUE || defined GBUFFERS_ENTITIES_TRANSLUCENT || defined GBUFFERS_HAND) && !defined MOD_COLORWHEEL
   #define TERRAIN_LABPBR
   uniform sampler2D normals;
   uniform sampler2D specular;
   uniform vec3 skyColor;
   #ifndef THE_NETHER
      uniform vec3 fogColor;
   #endif
   #include "/common/labpbr.glsl"
   #if defined ENABLE_SHADOWS || (defined GBUFFERS_HAND && defined OVERWORLD)
      uniform float rainStrength;
   #endif
#endif
uniform vec4 entityColor;

flat varying float lightSourceLevel;
varying float fogMix;
varying float sunHeight;
varying vec2 lightUV;
varying vec2 texUV;
varying vec3 feetPos;
varying vec3 gradientFogColor;

#ifdef GBUFFERS_TERRAIN
   varying vec4 color;
#else
   flat varying vec4 color;
#endif

#ifdef THE_END
   varying vec3 endTint;
#endif

#if BLOCK_REFLECTIONS > 0
   flat varying vec3 blockReflectivity;
   varying vec3 normal;
#endif

#ifdef GLOWING_ORES
   flat varying float isOre;
#endif

#if HAND_DYNAMIC_LIGHTING == 0 && !defined LAMB_DYNAMIC_LIGHTS
   uniform int heldBlockLightValue;
#elif HAND_DYNAMIC_LIGHTING == 1 && !defined LAMB_DYNAMIC_LIGHTS
   #define heldBlockLightValue 14
#endif

#include "/common/math.glsl"
#include "/common/getTorchColor.fsh"
#include "/common/getAmbientColor.glsl"

#if defined ENABLE_SHADOWS || defined TERRAIN_LABPBR
   #include "/common/transformations.glsl"
#endif

#ifdef ENABLE_SHADOWS
   uniform vec3 shadowLightPosition;

   varying vec3 lightColor;
   varying float diffuse;
   varying vec3 shadowReceiverNormal;

   #include "/common/shadow_lighting.glsl"
#endif

#ifdef TERRAIN_LABPBR
   #include "/common/surface_material.glsl"
#endif

void main() {
   if (fogMix > 0.999) {
      discard;
   }

   vec4 albedo = texture2D(gtexture, texUV);
   vec4 outlineTexture = albedo;
   vec4 outlineVertexColor = color;
   bool outlineUnlit = false;
   bool outlineUntinted = false;
#ifdef PACK_OUTLINE_MARKERS
#if defined GBUFFERS_HAND || defined GBUFFERS_ENTITIES_OPAQUE || defined GBUFFERS_ENTITIES_TRANSLUCENT
   // Read the original texel, not a filtered alpha that could accidentally
   // interpolate to a reserved marker at the edge of an ordinary sprite.
   ivec2 outlineSize = textureSize(gtexture,0);
   ivec2 outlinePixel = clamp(ivec2(floor(texUV*vec2(outlineSize))),ivec2(0),outlineSize-ivec2(1));
   float outlineAlpha = floor(texelFetch(gtexture,outlinePixel,0).a*255.0+0.5);
#ifdef GBUFFERS_HAND
   bool outlineItem = true;
#else
   bool outlineItem = integratedId >= 41001.0;
#endif
   outlineUnlit = outlineItem && (outlineAlpha == 200.0 || outlineAlpha == 252.0 || outlineAlpha == 253.0);
   outlineUntinted = outlineAlpha == 200.0;
#endif
#endif
#if defined GBUFFERS_HAND && HAND_DYNAMIC_LIGHTING >= 0 && !defined LAMB_DYNAMIC_LIGHTS
   // Outline packs replace vanilla glint with marked item texture pixels.
   // Only held-item programs register these markers, never mobs or drops.
   if (outlineUnlit && outlineTexture.a*outlineVertexColor.a > 0.01)
      imageAtomicOr(enchantedHeldImage,ivec2(0),1u);
#endif
   vec4 color  = color;
   bool resourceEntityFullbright=false;
   vec3 resourceEntityEmission=vec3(0.0);
#if defined GBUFFERS_ENTITIES_OPAQUE || defined GBUFFERS_ENTITIES_TRANSLUCENT
   // ETF's mob emissive draw uses Minecraft's packed FULL_BRIGHT lightmap.
   // Preserve that draw's texture-defined brightness instead of shading it again.
#ifdef PACK_FULLBRIGHT_ENTITIES
   resourceEntityFullbright=min(lightUV.x,lightUV.y)>0.96;
#endif
   if(resourceEntityFullbright)
      resourceEntityEmission=pow(max(albedo.rgb*color.rgb,vec3(0.0)),vec3(2.2))*LABPBR_EMISSION_STRENGTH*2.0;
#endif

   #ifdef GBUFFERS_TERRAIN
      float ambientOcclusion = color.a;
      color.a = 1.0;
   #else
      float ambientOcclusion = 1.0;
   #endif

   #ifdef MOD_COLORWHEEL
      vec2 lightUV;
      vec4 entityColor;

      clrwl_computeFragment(albedo, albedo, lightUV, ambientOcclusion, entityColor);
   #endif

   #ifdef TERRAIN_LABPBR
      SurfaceMaterial material = readSurfaceMaterial(albedo, color);
      ambientOcclusion *= material.occlusion;
   #endif

   vec4 ambient = getAmbientColor(lightUV.t, sunHeight);

   #ifdef THE_END
      ambient.rgb *= endTint;
   #endif

   #ifdef GLOWING_ORES
      ambient.rgb = mix(
         ambient.rgb,
         vec3(1.0, 0.9, 0.9),
         isOre * 0.3333*squaredLength(rescale(albedo.rgb, vec3(0.59), vec3(1.0)))
      );
   #endif

   albedo *= color;

   // render thunder
   albedo.a = entityId == 11000.0 ? 0.15 : albedo.a;
   // render entity color changes (e.g taking damage)
   albedo.rgb = mix(albedo.rgb, entityColor.rgb, entityColor.a);

   float albedoLuma = luma(albedo.rgb);

   #ifdef ENABLE_SHADOWS
      float materialDiffuse = diffuse;
      #ifdef TERRAIN_LABPBR
         if (pbrIsThin < 0.5) materialDiffuse = pbrDiffuseScale * clamp(2.5 * dot(material.normal, shadowWorldLight(shadowMapping, view2eye(shadowLightPosition))), -0.3333, 1.0);
      #endif
      bool receivesSun = materialDiffuse > 0.0;
      #ifdef TERRAIN_LABPBR
         receivesSun = receivesSun || material.hasSpecular;
      #endif
      DirectionalShadow sunlight = directionalShadow(lightUV.t, feetPos, shadowReceiverNormal, receivesSun);
      float lightStrength = materialDiffuse * sunlight.visibility;
      if (materialDiffuse < 0.0) lightStrength = materialDiffuse * rescale(lightUV.t, 0.3137, 0.6235);
      float lightBrightness = max(0.0, LIGHT_BRIGHTNESS - 0.5*pow3(albedoLuma));

      lightStrength = max(lightStrength, 0.75*lightSourceLevel);

      ambient.rgb *= mix(SHADOW_COLOR, vec3(1.0), lightStrength);
      ambient.rgb *= 0.75 + (lightBrightness * lightStrength) * lightColor * sunlight.tint;
   #endif

   // Bias only the field lookup into air; evaluate falloff at the actual surface.
   // Use the geometric normal so texture normal maps cannot move the lookup into solids.
   vec3 blockLightNormal = vec3(0.0);
   #ifdef TERRAIN_LABPBR
      blockLightNormal = normalize(pbrNormal);
   #endif

ambient.rgb += getTorchColor(lightUV.s, ambient.rgb, feetPos, blockLightNormal);


   #ifndef TERRAIN_LABPBR
      albedo.rgb *= ambientOcclusion;
   #endif

   albedo *= ambient;

   #ifdef TERRAIN_LABPBR
      vec3 V = normalize(-feetPos + gbufferModelViewInverse[3].xyz);
      vec3 fresnel = vec3(0.0);
      if (material.hasSpecular) {
      fresnel = labFresnel(material.reflectance, max(dot(material.normal, V), 0.0));
      float smoothReflection = pow(1.0 - material.roughness, 4.0);
      fresnel = mix(material.reflectance, fresnel, smoothReflection);
      fresnel = clamp(fresnel * LABPBR_SPECULAR_STRENGTH, 0.0, 1.0);
      }
      // Retain the miniature ambient palette, with a simple environment fallback.
      vec3 diffuseColor = pow(max(albedo.rgb, vec3(0.0)), vec3(2.2)) * ambientOcclusion;
      vec3 lit = diffuseColor * (1.0 - material.metal) * (vec3(1.0) - fresnel);
      if (material.hasSpecular) {
      vec3 environment = pow(max(ambient.rgb, vec3(0.0)), vec3(2.2));
      #ifdef SKY_REFLECTIONS
      #if COLOR_GRADING == 1 && (defined OVERWORLD || defined THE_SIFT)
         environment = labSkyEnvironment(reflect(-V, material.normal), material.roughness, skyColor, fogColor)
                     * smoothstep(0.3, 0.95, lightUV.t);
      #endif
      #endif
      lit += environment * fresnel * (1.0 - 0.5*material.roughness) * ambientOcclusion * material.reflectionCap;
      #if defined ENABLE_SHADOWS || (defined GBUFFERS_HAND && defined OVERWORLD)
         #ifdef ENABLE_SHADOWS
         vec3 L = shadowWorldLight(shadowMapping, view2eye(shadowLightPosition));
         float visibility = sunlight.visibility;
         #else
         // Keep held-tool directional highlights even when shadow maps are disabled.
         vec3 sunDirection = view2eye(sunPosition);
         vec3 L = normalize(sunDirection.y >= 0.0 ? sunDirection : -sunDirection);
         float visibility = 0.5*smoothstep(0.3,0.95,lightUV.t);
         vec3 lightColor = sunDirection.y >= 0.0 ? vec3(1.0,0.95,0.85) : MOON_COLOR;
         #endif
         float daylight = clamp(0.1*abs(sunHeight) - 0.4453, 0.0, 1.0);
         lit += labSpecular(material.normal, V, L, material.reflectance, material.roughness) * lightColor * LIGHT_BRIGHTNESS
              #ifdef ENABLE_SHADOWS
              * sunlight.tint
              #endif
              * max(visibility, 0.0) * daylight * (1.0 - rainStrength) * material.specularStrength
              * float(material.hasSpecular);
      #endif
      }

#if MATERIAL_MODE == 0
      // Integrated emission keeps its strength independent of labPBR controls.
      if (!material.authoredSpecular && (integratedId == 43001.0 || integratedId == 43002.0 || (integratedId >= 43201.0 && integratedId <= 43215.0) || (integratedId >= 43120.0 && integratedId <= 43123.0))) {
         // Dark saturated vein textures need a small HDR lift to reach bloom extraction.
         float veinPeak = max(material.baseColor.r,max(material.baseColor.g,material.baseColor.b));
         vec3 veinHue = material.baseColor/max(veinPeak,0.025);
         lit += veinHue*material.emission*0.9;
      } else {
      lit += material.baseColor * material.emission * (material.authoredSpecular ? LABPBR_EMISSION_STRENGTH : 2.0);
      }
#else
      lit += material.baseColor * material.emission * LABPBR_EMISSION_STRENGTH;
#endif
      if (material.poweredDust || material.circuitGlow>0.001) {
         // Thin, vertex-tinted dust needs HDR radiance to show red bloom.
         float dustPeak=max(material.baseColor.r,max(material.baseColor.g,material.baseColor.b));
         lit+=material.baseColor/max(dustPeak,0.001)*material.emission*(material.poweredDust ? 1.5 : 0.9);
      }
      #if COLOR_GRADING == 1
         // Preserve HDR lighting until the final exposure/tone mapping pass.
         albedo.rgb = pow(max(lit, vec3(0.0)), vec3(1.0/2.2));
      #else
         albedo.rgb = pow(labHighlightShoulder(lit, 0.65), vec3(1.0/2.2));
      #endif
   #endif

   #if defined THE_NETHER && defined NETHER_COLOR_GRADING
      albedo.rgb = mix(
         vec3(luma(albedo.rgb)),
         albedo.rgb,
         max(rescale(luma(ambient.rgb), 0.2, 0.6), rescale(albedoLuma, 0.15, 0.4))
      );
   #endif

   if(resourceEntityFullbright)
      albedo.rgb=pow(resourceEntityEmission,vec3(1.0/2.2));
   if(outlineUnlit) {
      albedo.rgb = outlineTexture.rgb*(outlineUntinted ? vec3(1.0) : outlineVertexColor.rgb);
      albedo.a = outlineTexture.a*outlineVertexColor.a;
   }
   float bloomAlpha = 1.0;
#if defined GBUFFERS_ENTITIES_OPAQUE || defined GBUFFERS_ENTITIES_TRANSLUCENT
   if (entityId == 40002) bloomAlpha = blazeBloomAlpha;
   bool isArmor = currentRenderedItemId == armorItemId;
   if (isArmor) bloomAlpha = armorBaseAlpha;
   #ifdef IRIS_INLINE_GLINT
      if (isArmor && mc_hasGlint()) {
         vec3 glint = mc_sampleGlint();
         albedo.rgb += glint * glint;
         bloomAlpha = armorBloomAlpha;
      }
   #endif
#endif
   albedo.rgb = mix(albedo.rgb, gradientFogColor, fogMix);

#if defined GBUFFERS_ENTITIES_OPAQUE || defined GBUFFERS_ENTITIES_TRANSLUCENT
   // Keep the texture and vertex alpha; the native render type selects blending.
   if(albedo.a<0.01) discard;
#endif
   #ifdef TEMPORAL_SHADOW_HISTORY
   /* RENDERTARGETS:0,6,7,5,2,12,10 */
   gl_FragData[6]=temporalShadowRecord;
   #else
   /* RENDERTARGETS:0,6,7,5,2,12 */
   #endif
   gl_FragData[0] = albedo;


   gl_FragData[3] = vec4(0.0);
   gl_FragData[4] = vec4(0.0);
   gl_FragData[5] = vec4(0.0);
#ifdef TERRAIN_LABPBR
   float receiverTag=material.emission;
#ifdef GBUFFERS_TERRAIN
   if (pbrIsThin>0.5) receiverTag=-1.0;
#elif defined GBUFFERS_HAND
   receiverTag=-3.0;
#else
   receiverTag=-2.0;
#endif
   gl_FragData[5] = vec4(material.baseColor,receiverTag);
#endif
   #ifdef TERRAIN_LABPBR
      gl_FragData[1] = vec4(material.normal * 0.5 + 0.5, 1.0);
      #if BLOCK_REFLECTIONS > 0
         float reflectionWeight = (1.0 - fogMix) * pow(1.0 - material.roughness, 4.0)
                                * min(1.0, material.specularStrength) * float(material.hasSpecular);
      #else
         float reflectionWeight = 0.0;
      #endif
      gl_FragData[2] = vec4(reflectionWeight, material.roughness, 0.75, bloomAlpha);
      gl_FragData[3] = vec4(material.reflectance, material.metal);
   #elif BLOCK_REFLECTIONS > 0
      float reflectivity = max(0.0, (albedoLuma - blockReflectivity.y) * blockReflectivity.x * 0.2*BLOCK_REFLECTIONS);

      gl_FragData[1] = vec4(normal, 1.0);
      gl_FragData[2] = vec4(reflectivity, blockReflectivity.z, 0.5, bloomAlpha);
   #else
      gl_FragData[1] = vec4(vec3(0.0), 1.0);
      gl_FragData[2] = vec4(vec3(0.0), bloomAlpha);
   #endif
}
