float vvCausticPattern(vec3 worldPosition) {
   ivec2 atlasSize = textureSize(waterCausticTex,0);
   float width = float(max(atlasSize.x,1));
   float frames = float(max(atlasSize.y/max(atlasSize.x,1),1));
   // Bedrock renderer caustics: 64 frames, 0.09 seconds per frame.
   float frame = mod(floor(frameTimeCounter*CAUSTICS_SPEED/0.09),frames);
   // Match Bedrock's inverse scale convention and retain the original texels.
   // Anchor light cells at block texture pixel centers before scaling the atlas.
   // All animation frames therefore share the same world-space 16x16 grid.
   float gridSize = float(CAUSTICS_PIXELS);
   vec2 gridPosition = (floor(worldPosition.xz * gridSize) + 0.5) / gridSize;
   vec2 tile = (floor(fract(gridPosition/max(CAUSTICS_SCALE,0.01))*width)+0.5)/width;
   vec2 uv = vec2(tile.x,(tile.y+frame)/frames);
   float value = texture2DLod(waterCausticTex,uv,0.0).r;
   return pow(max(value,0.0),CAUSTICS_POWER);
}
// Smooth only the suspended-light pattern. Keep block-aligned bed caustics crisp.
float vvVolumeCaustics(vec2 position) {
   ivec2 atlas=textureSize(waterCausticTex,0);
   int side=max(atlas.x,1);
   int frames=max(atlas.y/side,1);
   int frame=int(mod(floor(frameTimeCounter*CAUSTICS_SPEED/0.09),float(frames)));
   vec2 pixel=position/max(CAUSTICS_SCALE,0.01)*float(side)-0.5;
   ivec2 base=ivec2(floor(pixel));
   vec2 f=fract(pixel);
   float value=0.0;
   for(int x=0;x<2;x++) for(int y=0;y<2;y++) {
      ivec2 p=ivec2(mod(vec2(base+ivec2(x,y)),float(side)));
      float weight=(x==0 ? 1.0-f.x : f.x)*(y==0 ? 1.0-f.y : f.y);
      value+=texelFetch(waterCausticTex,ivec2(p.x,p.y+frame*side),0).r*weight;
   }
   return pow(max(value,0.0),CAUSTICS_POWER);
}
float vvVolumeShaftCoverage(vec2 position) {
   vec2 grid=position/4.0-0.5;
   vec2 cell=floor(grid);
   vec2 f=fract(grid); f=f*f*(3.0-2.0*f);
   float value=0.0;
   for(int x=0;x<2;x++) for(int y=0;y<2;y++) {
      float hash=fract(sin(dot(cell+vec2(float(x),float(y)),vec2(127.1,311.7)))*43758.5453);
      float weight=(x==0 ? 1.0-f.x : f.x)*(y==0 ? 1.0-f.y : f.y);
      value+=step(0.75,hash)*weight;
   }
   return value;
}
vec3 vvCausticSunColor() {
#ifdef OVERWORLD
   float elevation = max(normalize(view2eye(sunPosition)).y,0.0);
   float evening = smoothstep(9500.0,11000.0,float(worldTime))*(1.0-smoothstep(15000.0,17000.0,float(worldTime)));
   vec3 lowSun = mix(vec3(1.0,0.78,0.52),vec3(1.0,0.38,0.12),evening);
   return mix(lowSun,vec3(1.0),smoothstep(0.08,0.65,elevation));
#else
   return vec3(1.0);
#endif
}

vec3 vvWaterSurfaceTint(vec3 scene) {
   vec4 data = texture2D(colortex2,texUV);
   if (data.a <= 0.5) return scene;
   vec3 tint = pow(waterStyledTint(data.rgb),vec3(2.2));
   float peak = max(tint.r,max(tint.g,tint.b));
   if (peak < 0.0001) return scene;
   return scene*mix(vec3(1.0),tint/peak,0.15);
}
vec3 vvWaterFog(vec3 scene, vec3 startPosition, vec3 endPosition) {
#ifdef WATER_VOLUMETRICS
   vec3 segment = endPosition - startPosition;
   float range = min(length(segment), 96.0);
   if (WATER_FOG_DENSITY <= 0.0 || range < 0.001) return scene;
   bool submerged = isEyeInWater == 1;
   vec4 surfaceTint = texture2D(colortex2, texUV);
   bool useSurfaceTint = !submerged && surfaceTint.a > 0.5;
   vec3 tint = submerged ? fogColor : (useSurfaceTint ? surfaceTint.rgb : vec3(0.25, 0.46, 0.75));
   float density = submerged ? 1.45 * mix(1.0, 0.45, clamp(nightVision, 0.0, 1.0)) : 1.0;
   vec3 extinction = WATER_FOG_DENSITY * 2.5 * density * waterTintExtinction(tint);
   vec3 scattering = WATER_FOG_DENSITY * 1.40 * density * WATER_SCATTERING * waterScatteringCoefficients();
   vec3 inverseExtinction = 1.0 / max(extinction, vec3(0.00001));
   vec2 lightmap = clamp(vec2(eyeBrightnessSmooth) / 240.0, 0.0, 1.0);
   if (useSurfaceTint) lightmap = clamp((vec2(texture2D(colortex7, texUV).a, surfaceTint.a) - 0.6) / 0.4, 0.0, 1.0);
   float ambient = max(CAVE_AMBIENT, max(lightmap.y, 0.6 * lightmap.x));
   #ifdef OVERWORLD
      ambient *= 0.65;
   #endif

   float opticalLength = range;
   vec3 shaftRadiance = vec3(0.0);
   #if WATER_VOLUMETRIC_SAMPLES > 0
      vec3 direction = normalize(segment);
      vec3 worldStart = feet2world(view2feet(startPosition));
      vec3 worldDirection = view2eye(direction);
      float sampleOffset = vvVolumeSampleOffset();
      vec3 current = vec3(0.0, frameTimeCounter * 0.025, 0.0);
      // Ambient scattering is constant along the ray, so a single
      // Beer-Lambert evaluation uses the accumulated optical length.
      int densitySamples = vvVolumeSampleCount(range, 52.0, min(WATER_VOLUMETRIC_SAMPLES, 12));
      float stepLength = range / float(densitySamples);
      opticalLength = 0.0;
      for (int i = 0; i < densitySamples; ++i) {
         vec3 samplePosition = worldStart + worldDirection * ((float(i) + sampleOffset) * stepLength);
         opticalLength += mix(0.85, 1.15, vvFogNoise(samplePosition * 0.16 + current)) * stepLength;
      }

      #ifdef WATER_LIGHT_SHAFTS
      #ifdef OVERWORLD
         vec3 sun = normalize(view2eye(sunPosition));
         float daylight = smoothstep(0.0, 0.12, sun.y) * (1.0 - rainStrength) * lightmap.y;
         vec3 particles = max(waterScatteringCoefficients() - vec3(0.002, 0.006, 0.010), vec3(0.0));
         float murkiness = dot(particles, vec3(0.333333)) + clamp(WATER_CDOM, 0.0, 15.0) * 0.001;
         float strength = smoothstep(0.0001, 0.0025, murkiness) * daylight;
         if (submerged && strength > 0.0) {
            float shaftRange = min(range, 30.0);
            int shaftSamples = vvVolumeSampleCount(shaftRange, 24.0, WATER_VOLUMETRIC_SAMPLES);
            float shaftStep = shaftRange / float(shaftSamples);
            vec3 footprint = vvVolumetricShadowFootprint(worldDirection * shaftStep);
            float phase = 0.35 + min(vvForwardPhase(dot(direction, normalize(sunPosition))), 4.0);
            vec3 shaftColor = scattering * inverseExtinction * vvCausticSunColor() * (8.0 * phase * strength);
            float meanDensity = opticalLength / range;
            float opticalStep = shaftStep * meanDensity;
            vec3 scatteringWeight = 1.0 - exp(-extinction * opticalStep);
            vec3 transmission = vec3(1.0);
            for (int i = 0; i < shaftSamples; ++i) {
               float distance = (float(i) + sampleOffset) * shaftStep;
               vec3 samplePosition = worldStart + worldDirection * distance;
               vec2 column = samplePosition.xz - samplePosition.y * sun.xz / max(sun.y, 0.12);
               float opening = vvVolumeShaftCoverage(column);
               if (opening > 0.0) {
                  float pattern = opening * vvVolumeCaustics(column * 0.2);
                  vec2 shadow = vvVolumetricSunVisibility(samplePosition, footprint);
                  float fade = 1.0 - smoothstep(22.0, 30.0, distance);
                  shaftRadiance += transmission * scatteringWeight * shaftColor * (pattern * (shadow.x + shadow.y) * fade);
               }
               transmission *= 1.0 - scatteringWeight;
               if (max(transmission.r, max(transmission.g, transmission.b)) < 0.005) break;
            }
         }
      #endif
      #endif
   #endif
   vec3 transmission = exp(-extinction * opticalLength);
   vec3 ambientRadiance = scattering * inverseExtinction * ambient * (1.0 - transmission);
   return scene * transmission + ambientRadiance + shaftRadiance;
#else
   return scene;
#endif
}
