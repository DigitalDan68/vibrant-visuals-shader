// Fixed per-pixel stratification breaks up coherent march planes without
// animating noise or introducing temporal shimmer when the camera is still.
float vvFogNoise(vec3 p);

float vvVolumeSampleOffset() {
   return 0.35+0.30*fract(52.9829189*fract(dot(gl_FragCoord.xy,vec2(0.06711056,0.00583715))));
}
float vvForwardPhase(float cosine) {
   float g = 0.55;
   return (1.0-g*g)/pow(max(1.0+g*g-2.0*g*cosine,0.01),1.5);
}
// Use the selected budget on long rays and keep a minimum on short rays.
int vvVolumeSampleCount(float distance, float fullBudgetDistance, int budget) {
   int shortRayMinimum = min(budget,8);
   int distanceSamples = int(ceil(float(budget)*min(distance/fullBudgetDistance,1.0)));
   return max(shortRayMinimum,distanceSamples);
}

vec3 vvVolumetricsBetween(vec3 scene,vec3 airStart,vec3 viewPos) {
#if COLOR_GRADING == 1 && VOLUMETRIC_SAMPLES > 0 && defined ENABLE_SHADOWS && defined OVERWORLD && defined ENABLE_FOG
   if (VOLUMETRIC_STRENGTH <= 0.0) return scene;
   // Eye skylight controls outdoor haze, but cannot tell whether sunlight
   // enters the cave farther along the view ray through a ceiling opening.
   float atmosphereAccess = clamp(float(eyeBrightnessSmooth.y)/240.0,0.0,1.0);
   if (isEyeInWater == 1 && length(airStart)>0.001) {
      vec4 surfaceTint = texture2D(colortex2,texUV);
      if(surfaceTint.a>0.5)
         atmosphereAccess=max(atmosphereAccess,clamp((surfaceTint.a-0.6)/0.4,0.0,1.0));
   }
   float atmosphereWeight = smoothstep(0.02,0.25,atmosphereAccess);

   float airLength = length(viewPos-airStart);
   if(airLength<0.001) return scene;
   float range = min(airLength,160.0);
   vec3 direction = (viewPos-airStart)/airLength;
   float sunUp = normalize(view2eye(sunPosition)).y;
   float daylight = smoothstep(-0.02,0.12,sunUp)*(1.0-rainStrength);
   float moonUp=normalize(view2eye(moonPosition)).y;
   float moonlight=smoothstep(0.0,0.12,moonUp)*(1.0-smoothstep(-0.02,0.02,sunUp))*(1.0-rainStrength);
   float caveLightStrength=daylight+0.25*moonlight;
   // A skylit cave can already exceed the outdoor haze threshold. Keep the
   // shaft boost until the eye is genuinely outside, not just near an opening.
   float caveWeight = isEyeInWater == 0
      ? (1.0-smoothstep(0.35,0.90,atmosphereAccess))*CAVE_RAY_STRENGTH : 0.0;
   if(atmosphereWeight<0.001 && caveWeight*caveLightStrength<0.001) return scene;
   float phase = vvForwardPhase(dot(direction,normalize(sunPosition)));
   vec3 sunlight = mix(vec3(1.0,0.34,0.08),vec3(1.0,0.93,0.8),smoothstep(0.0,0.5,sunUp));
   // Normalize the moon tint's luminance so its blue hue does not multiply
   // another brightness reduction on top of the requested quarter strength.
   vec3 lumaWeights=vec3(0.2126,0.7152,0.0722);
   vec3 moonTint=MOON_COLOR/max(dot(MOON_COLOR,lumaWeights),0.0001)
      *dot(vec3(1.0,0.93,0.8),lumaWeights);
   float moonRayPhase=0.5+min(vvForwardPhase(dot(direction,normalize(moonPosition))),4.0);
   float twilight = 0.0;
#ifdef TWILIGHT_RAYS
   twilight = smoothstep(-0.025,0.035,sunUp)*(1.0-smoothstep(0.12,0.35,sunUp))*TWILIGHT_RAY_STRENGTH;
#endif
   vec3 ambient = pow(max(isEyeInWater == 1 ? skyColor : vvDryBiomeFogColor(fogColor),vec3(0.0)),vec3(2.2))*0.35;
   int raySamples = vvVolumeSampleCount(range,96.0,VOLUMETRIC_SAMPLES);
   // Eight outdoor haze steps can jump entirely over a narrow cave sunbeam.
   // Retain the selected quality above this cave-only minimum (maximum 128).
   if(caveWeight*caveLightStrength>0.001) raySamples=max(raySamples,32);
   float stepLength = range/float(raySamples);
   vec3 relativeOrigin = view2feet(airStart);
   vec3 worldStep = view2eye(direction * stepLength);
   vec3 shadowStep = shadowScreenDirection(worldStep, shadowMapping);
   vec3 shadowOrigin = shadowScreenPosition(relativeOrigin, shadowMapping);
   vec3 shadowFootprint = vvVolumetricShadowFootprint(worldStep);
   float rayPhase=0.5+min(phase,4.0);
   vec3 caveLight=sunlight*daylight*rayPhase+moonTint*(0.25*moonlight)*moonRayPhase;
   bool blendCaveAndOutdoor=caveWeight>0.001 && atmosphereWeight>0.001;
   float transmission = 1.0;
   vec3 radiance = vec3(0.0);
   vec3 twilightRadiance = vec3(0.0);
   vec3 caveRadiance = vec3(0.0);
   float sampleOffset=vvVolumeSampleOffset();
   for (int i=0;i<raySamples;++i) {
      float sampleIndex = float(i) + sampleOffset;
      vec3 world = relativeOrigin + cameraPosition + worldStep * sampleIndex;
      float density = FOG_DENSITY*atmosphereWeight*mix(0.75,1.25,vvFogNoise(world*0.025));
      if (isEyeInWater == 0) density *= mix(1.0,8.0,max(clamp(vvDryBiomeDust,0.0,1.0),clamp(vvPaleGarden,0.0,1.0)));
#ifdef HEIGHT_FOG
      density *= clamp(exp(-(world.y-FOG_HEIGHT)/48.0),0.25,1.5);
#endif
      float segment = exp(-stepLength*density*VOLUMETRIC_STRENGTH/192.0);
      // Both lighting terms share the mapped samples. Only outdoor haze gets
      // a skylight fallback for the portion outside the shadow map.
      vec2 shadow = volumeShadowVisibility(shadowOrigin + shadowStep * sampleIndex, shadowFootprint);
      float sunVisibility=shadow.x+shadow.y*atmosphereWeight;
      float caveSunVisibility=blendCaveAndOutdoor ? shadow.x : sunVisibility;
      vec3 light=ambient+sunlight*daylight*phase*sunVisibility*0.18;
      if (caveWeight > 0.0 && caveLightStrength > 0.0 && caveSunVisibility > 0.0) {
         // Attenuate by world height and fade before the march limit.
         float caveDepthFade=exp(-max(CAVE_RAY_FADE_HEIGHT-world.y,0.0)/28.0);
         float caveRangeFade=1.0-smoothstep(120.0,160.0,(float(i)+0.5)*stepLength);
         caveRadiance += transmission*caveLight*caveSunVisibility*caveWeight
                       *FOG_DENSITY*VOLUMETRIC_STRENGTH*stepLength*0.025
                       *caveDepthFade*caveRangeFade
                       *mix(0.85,1.15,vvFogNoise(world*0.04));
      }
      float rayFringe = 0.0;
      if (twilight > 0.0 && sunVisibility < 0.5) {
         // Very faint illumination at shadow boundaries; no artificial repeating stripes.
         rayFringe = 0.055*sunVisibility*(1.0-sunVisibility);
      }
      twilightRadiance += transmission*sunlight*twilight*daylight*rayPhase*(sunVisibility+rayFringe)
                        *density*stepLength*0.015;
      radiance += transmission*(1.0-segment)*light;
      transmission *= segment;
   }
   twilightRadiance /= vec3(1.0)+twilightRadiance/0.45;
   float caveRadianceLimit=0.25*mix(1.0,0.25,moonlight);
   caveRadiance /= vec3(1.0)+caveRadiance/caveRadianceLimit;
   return scene*transmission+radiance+twilightRadiance+caveRadiance;
#else
   return scene;
#endif
}

vec3 vvSandSpecks(vec3 scene,vec3 viewPos) {
#if defined OVERWORLD && defined ENABLE_FOG
   float storm=clamp(vvDryBiomeDust,0.0,1.0);
   float outside=smoothstep(0.1,0.5,float(eyeBrightnessSmooth.y)/240.0);
   if (storm<0.001 || outside<0.001 || isEyeInWater!=0) return scene;
   float limit=min(length(viewPos),28.0);
   if (limit<0.2) return scene;
   vec3 ray=normalize(view2feet(viewPos));
   vec3 wind=normalize(vec3(1.0,0.08,0.45));
   vec3 axis=normalize(cross(wind,vec3(0.0,1.0,0.0)));
   vec3 vertical=cross(axis,wind);
   float facing=dot(ray,wind);
   if (abs(facing)<0.025) return scene;
   float thunder=clamp(thunderStrength,0.0,1.0);
   float windTime=frameTimeCounter*mix(1.0,2.0,thunder);
   float drift=windTime*4.0;
   float origin=dot(cameraPosition,wind)-drift;
   float first=floor(origin/1.8);
   vec3 sand=vvStormSandTint()*0.8*max(dot(fogColor,vec3(0.2126,0.7152,0.0722)),0.035);
   for(int layer=0;layer<16;++layer) {
      float plane=first+(facing>0.0 ? float(layer)+1.0 : -float(layer));
      float distance=(plane*1.8-origin)/facing;
      if(distance<=0.2 || distance>=limit) continue;
      vec3 hit=cameraPosition+ray*distance;
      vec2 position=vec2(dot(hit,axis),dot(hit,vertical))-vec2(windTime*0.15,windTime*0.08);
      vec2 cell=floor(position);
      float seed=fract(sin(dot(cell,vec2(12.9898,78.233))+plane*37.13)*43758.5453);
      if(seed<mix(0.89,0.68,thunder)) continue;
      vec2 center=vec2(fract(seed*17.31),fract(seed*43.71))*0.8+0.1;
      // Camera-facing square centered on a drifting world-space grain.
      vec3 grain=wind*(plane*1.8+drift)
                +axis*(cell.x+center.x+windTime*0.15)
                +vertical*(cell.y+center.y+windTime*0.08);
      vec3 grainView=feet2view(grain-cameraPosition);
      vec3 viewRay=normalize(viewPos);
      if (grainView.z>=-0.1 || abs(viewRay.z)<0.001) continue;
      float grainDistance=grainView.z/viewRay.z;
      if(grainDistance<=0.2 || grainDistance>=limit) continue;
      vec2 delta=(viewRay*grainDistance-grainView).xy/0.04;
      float edge=max(abs(delta.x),abs(delta.y));
      float speck=(1.0-smoothstep(0.85,1.0,edge))*exp(-grainDistance/22.0);
      scene=mix(scene,sand,speck*storm*outside*0.7);
   }
#endif
   return scene;
}

vec3 vvVolumetrics(vec3 scene,vec3 viewPos) {
   return vvSandSpecks(vvVolumetricsBetween(scene,vec3(0.0),viewPos),viewPos);
}
