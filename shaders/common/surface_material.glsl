#if MATERIAL_MODE == 0
#include "/common/integrated_material.glsl"
#endif

struct SurfaceMaterial {
   vec3 normal;
   vec3 baseColor;
   vec3 reflectance;
   float roughness;
   float metal;
   float emission;
   float occlusion;
   float specularStrength;
   float reflectionCap;
   float circuitGlow;
   bool hasSpecular;
   bool authoredSpecular;
   bool poweredDust;
};

SurfaceMaterial readSurfaceMaterial(vec4 albedo, vec4 vertexColor) {
   vec4 packNormal = texture2D(normals,texUV);
   vec4 packSpecular = texture2D(specular,texUV);
   bool hasPackSpecular = any(greaterThan(abs(packSpecular),vec4(0.5/255.0)));
   bool hasPackNormal = any(greaterThan(abs(packNormal-vec4(127.0/255.0,127.0/255.0,1.0,1.0)),vec4(1.5/255.0)));
#if MATERIAL_MODE == 1
   vec4 normalSample = packNormal;
   vec4 specSample = packSpecular;
#else
   vec4 normalSample = vec4(0.5,0.5,1.0,1.0);
   IntegratedMaterial integrated = readIntegratedMaterial(albedo);
   float rough = integrated.roughness;
   float metal = integrated.metal;
   float emit = integrated.emission;
   vec4 specSample = vec4(1.0-sqrt(rough),mix(0.04,230.0/255.0,metal),0.0,min(emit,0.99)*254.0/255.0);
#endif
#if MATERIAL_MODE == 0
   if (hasPackNormal) normalSample=packNormal;
   if (hasPackSpecular) specSample=packSpecular;
#endif
   vec3 N = normalize(pbrNormal);
   vec3 T = pbrTangent.xyz - N * dot(N, pbrTangent.xyz);
   float tangentSign = pbrTangent.w;
   #ifndef GBUFFERS_TERRAIN
   vec3 dx = dFdx(feetPos), dy = dFdy(feetPos);
   vec2 ux = dFdx(texUV), uy = dFdy(texUV);
   float determinant = ux.x*uy.y-ux.y*uy.x;
   if (abs(determinant)>0.000001) {
      T = (dx*uy.y-dy*ux.y)/determinant;
      T -= N*dot(N,T);
      vec3 derivativeB = (-dx*uy.x+dy*ux.x)/determinant;
      tangentSign = dot(cross(N,T),derivativeB)<0.0 ? -1.0 : 1.0;
   }
   #endif
   // A missing tangent must not produce NaNs.
   if ((MATERIAL_MODE == 1 || hasPackNormal) && pbrIsThin < 0.5 && dot(T, T) > 0.00001) {
      T = normalize(T);
      vec3 B = cross(N, T) * sign(tangentSign);
      vec2 xy = normalSample.rg * 2.0 - 1.0;
      xy.y = -xy.y; // labPBR uses DirectX (Y-) normals.
      xy *= LABPBR_NORMAL_STRENGTH;
      xy /= max(1.0, length(xy));
      N = normalize(mat3(T, B, N) * vec3(xy, sqrt(max(0.0, 1.0 - dot(xy, xy)))));
   }
   float pbrEmission = specSample.a < 254.5/255.0 ? specSample.a * 255.0/254.0 : 0.0;
#if MATERIAL_MODE == 0
   if (!hasPackSpecular) pbrEmission = emit;
#endif
   if (!hasPackSpecular && integratedId >= 30020.0 && integratedId <= 30022.0)
      pbrEmission = max(pbrEmission, PORTAL_EMISSION);
   // Powered dust retains its requested glow even if a pack supplies
   // only roughness/metal maps. Stronger pack emission still wins.
   bool poweredDust = integratedId >= 43201.0 && integratedId <= 43215.0;
   if (poweredDust)
      pbrEmission = max(pbrEmission, 3.0 * pow((integratedId - 43200.0) / 15.0, 5.0) * INTEGRATED_EMISSION);
   float circuitGlow=0.0;
   if (integratedId >= 43301.0 && integratedId <= 43303.0) {
      // Lit red torch tips and traces, excluding gray stone and brown stems.
      circuitGlow=smoothstep(0.4,0.7,albedo.r)
                 *smoothstep(0.12,0.3,albedo.r-max(albedo.g,albedo.b));
      pbrEmission=max(pbrEmission,1.5*circuitGlow*INTEGRATED_EMISSION);
   }
   // Resource packs control entity emission, with the requested blaze fallback.
#if defined GBUFFERS_ENTITIES_OPAQUE || defined GBUFFERS_ENTITIES_TRANSLUCENT
   if (!hasPackSpecular && integratedId >= 40000.0 && integratedId < 41000.0) pbrEmission=0.0;
#endif
#if MATERIAL_MODE == 0
   // Warm blaze body and rods glow; dark facial pixels retain their contrast.
   if (!hasPackSpecular && integratedId == 40002.0)
      pbrEmission = smoothstep(0.20,0.55,albedo.r)*smoothstep(0.06,0.20,albedo.r-albedo.b)*INTEGRATED_EMISSION;
#endif
#if MATERIAL_MODE == 0
   if (!hasPackSpecular && integratedId == 40008.0)
      pbrEmission = 1.5*smoothstep(0.60,0.85,albedo.r)*smoothstep(0.20,0.40,albedo.r-albedo.b)*INTEGRATED_EMISSION;
#endif
   if (!hasPackSpecular && integratedId==40010.0) {
      // The core is pink/purple; glass borders and the bedrock base are neutral.
      float crystalCore=smoothstep(0.08,0.25,min(albedo.r,albedo.b)-albedo.g)
                       *smoothstep(0.45,0.80,max(albedo.r,albedo.b));
      pbrEmission=1.6*crystalCore*INTEGRATED_EMISSION;
   }
   float pbrMetal = step(229.5/255.0, specSample.g) * (1.0 - pbrIsThin) * LABPBR_METAL_FACTOR;
   // Preserve authored resource-pack emission; mask native integrated animations.
   if (!hasPackSpecular) pbrEmission*=vvAnimatedEmission(integratedId,texUV,albedo.rgb);
   if (!hasPackSpecular && (integratedId==43001.0 || integratedId==43002.0) && abs(pbrNormal.y)>0.5)
      pbrEmission=0.0; // Static stem end-grain is not part of the vein animation.
   if (!hasPackSpecular && integratedId==42018.0) {
      // Only the tiny vivid cyan flecks, not the broad dark teal sculk
      // patches or pale bone highlights around the rim.
      float exterior=smoothstep(0.30,0.50,min(albedo.g,albedo.b)-albedo.r)
                    *smoothstep(0.40,0.56,max(albedo.g,albedo.b));
      pbrEmission=max(pbrEmission,exterior*(1.0-step(0.9,pbrNormal.y))*INTEGRATED_EMISSION);
   }
   float pbrRoughness = clamp(pow(1.0 - specSample.r, 2.0) * LABPBR_ROUGHNESS_SCALE, 0.04, 1.0);
#if MATERIAL_MODE == 0
   if (!hasPackSpecular) {
      pbrMetal = metal*(1.0-pbrIsThin)*LABPBR_METAL_FACTOR;
      pbrRoughness = rough;
   }
#endif
   // Widen undersampled highlights instead of allowing specular fireflies.
   if (MATERIAL_MODE == 1 || hasPackNormal) {
   vec3 normalDx = dFdx(N);
   vec3 normalDy = dFdy(N);
   float variance = 0.25 * (dot(normalDx, normalDx) + dot(normalDy, normalDy));
   pbrRoughness = sqrt(min(1.0, pbrRoughness*pbrRoughness + variance));
   }
   bool pbrHasSpecular = pbrIsThin < 0.5 && ((MATERIAL_MODE == 1 || hasPackSpecular) ? dot(specSample.rgb, specSample.rgb) > 0.0 : specSample.r > 0.001);
   float pbrSpecularStrength = LABPBR_SPECULAR_STRENGTH;
   float integratedReflectionCap = 1.0;
#if MATERIAL_MODE == 0 && defined GBUFFERS_TERRAIN
   if (!hasPackSpecular) {
      pbrSpecularStrength = min(max(pbrSpecularStrength,0.0),0.25);
      integratedReflectionCap = 0.25;
   }
#endif
   vec3 pbrBase = pow(max(albedo.rgb * vertexColor.rgb, vec3(0.0)), vec3(2.2));
   float dielectricF0 = specSample.g >= 229.5/255.0 ? 0.04 : specSample.g;
#if MATERIAL_MODE == 0
   if (!hasPackSpecular) dielectricF0 = 0.04;
#endif
   vec3 pbrF0 = mix(vec3(dielectricF0), pbrBase, pbrMetal);
#if MATERIAL_MODE == 0
   if (!hasPackSpecular && (integratedId == 30001.0 || integratedId == 20013.0 ||
                           integratedId == 40001.0 || integratedId == 41001.0)) {
      // Internal iron reflectance uses unshaded texture color.
      pbrF0 = mix(vec3(dielectricF0),clamp(pow(max(albedo.rgb,vec3(0.0)),vec3(2.2))*1.5,vec3(0.08),vec3(0.58)),pbrMetal);
   }
#endif

#if MATERIAL_MODE == 0
   if (!hasPackSpecular && (integratedId == 20007.0 || integratedId == 20008.0 ||
                           integratedId == 42014.0 || integratedId == 10984.0 || integratedId == 43003.0 || (integratedId >= 43101.0 && integratedId <= 43103.0) || (integratedId >= 43111.0 && integratedId <= 43113.0) || (integratedId >= 43120.0 && integratedId <= 43123.0))) {
      // Internal copper uses texture-based reflectance; patina controls coverage.
      // Partial integrated metal coverage keeps the underlying texture readable.
      vec3 copperReflectance = clamp(pow(max(albedo.rgb,vec3(0.0)),vec3(2.2))*2.0,vec3(0.015),vec3(0.85));
      pbrF0 = mix(vec3(dielectricF0),copperReflectance,pbrMetal);
   }
#endif

#if MATERIAL_MODE == 0
   if (!hasPackSpecular && (integratedId == 30002.0 || integratedId == 41002.0 || integratedId == 41005.0))
      pbrF0 = mix(vec3(dielectricF0),pbrBase,pbrMetal);
#endif

   return SurfaceMaterial(N, pbrBase, pbrF0, pbrRoughness, pbrMetal, pbrEmission,
                          mix(1.0, normalSample.b, LABPBR_AO_STRENGTH), pbrSpecularStrength,
                          integratedReflectionCap, circuitGlow, pbrHasSpecular, hasPackSpecular, poweredDust);
}
