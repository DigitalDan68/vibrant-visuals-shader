#ifdef THE_END
uniform float endFlashIntensity;
uniform vec3 endFlashPosition;
#endif
#ifdef THE_END
uniform sampler2D endSkyTex;
#endif
vec3 vvEndSky(vec3 direction) {
#ifdef THE_END
   // Map the native repeating End texture onto six sky faces. Dominant-axis
   // projection keeps the texture finite at the poles and across the horizon.
   vec3 axis = abs(direction);
   vec2 uv;
   if (axis.x >= axis.y && axis.x >= axis.z)
      uv = direction.zy / max(axis.x,0.0001);
   else if (axis.y >= axis.z)
      uv = direction.xz / max(axis.y,0.0001);
   else
      uv = direction.xy / max(axis.z,0.0001);
   // Original End sky tiles the texture sixteen times across each face.
   // Explicit wrapping also works when the custom sampler clamps its edges.
   vec2 tiledUV = fract((uv*0.5+0.5)*16.0);
   vec3 textureColor = texture2D(endSkyTex,tiledUV).rgb;
   // Vanilla renders this texture with a dim grey vertex tint.
   // A black star field stays visible between native End flashes.
   vec2 starUV=(uv*0.5+0.5)*END_STARS_AMOUNT;
   vec2 starCell=floor(starUV);
   float faceSeed=axis.x>=axis.y && axis.x>=axis.z ? 13.0 : (axis.y>=axis.z ? 37.0 : 71.0);
   faceSeed+=dot(sign(direction),vec3(3.0,5.0,7.0));
   float starHash=fract(sin(dot(starCell,vec2(127.1,311.7))+faceSeed)*43758.5453);
   float starRadius=length(fract(starUV)-0.5);
   float star=step(0.9975,starHash)*(1.0-smoothstep(0.08,0.22,starRadius));
   float twinkle=0.8+0.2*sin(frameTimeCounter*END_STARS_SPEED+starHash*100.0);
   vec3 sky=vec3(0.72,0.77,1.0)*star*twinkle*END_STARS_OPACITY;
#ifdef END_FLASH_SKY
   // Light wells upward from the void, fading to black toward the zenith.
   float flash=max(endFlashIntensity,0.0)*END_FLASH_STRENGTH;
   float voidGradient=pow(1.0-smoothstep(-0.45,0.85,direction.y),1.6);
   // Vanilla Enderman eye highlight: RGB 224,121,250 (#E079FA).
   vec3 flashColor=pow(vec3(224.0,121.0,250.0)/255.0,vec3(2.2));
   sky+=flashColor*flash*voidGradient*END_SKY_GLOW;
#endif
   return sky;
#else
   return vec3(0.0);
#endif
}

float vvFogNoise(vec3 p) {
   vec3 cell = floor(p);
   vec3 f = fract(p); f = f*f*(3.0-2.0*f);
   float n = dot(cell, vec3(1.0, 57.0, 113.0));
   vec4 low = fract(sin(n + vec4(0.0, 1.0, 57.0, 58.0)) * 43758.5453);
   vec4 high = fract(sin(n + vec4(113.0, 114.0, 170.0, 171.0)) * 43758.5453);
   float a = mix(mix(low.x,low.y,f.x),mix(low.z,low.w,f.x),f.y);
   float b = mix(mix(high.x,high.y,f.x),mix(high.z,high.w,f.x),f.y);
   return mix(a,b,f.z);
}
vec3 vvDimensionFog(vec3 scene, vec3 viewPosition) {
   #if COLOR_GRADING == 1 && defined DIMENSION_VOLUMETRICS && VOLUMETRIC_SAMPLES > 0 && defined ENABLE_FOG
      #if defined THE_END || defined THE_SIFT
         if (DIMENSION_FOG_STRENGTH <= 0.0 || isEyeInWater != 0 || blindness > 0.0 || darknessFactor > 0.0) return scene;
         #ifdef THE_NETHER
            float range = NETHER_FOG_DISTANCE;
            float start = 8.0;
            vec3 fogTint = fogColor;
            float falloff = 0.4;
         #elif defined THE_SIFT
            float range = SIFT_FOG_DISTANCE;
            float start = 16.0;
            vec3 fogTint = mix(vec3(0.64,0.76,0.7),vec3(0.035,0.065,0.15),siftNightWeight(float(worldTime)));
            float falloff = 0.65;
         #else
            float range = END_FOG_DISTANCE;
            float start = 16.0;
            vec3 fogTint = mix(fogColor, vec3(0.19,0.13,0.28),0.7);
            float falloff = 0.6;
         #endif
         float distanceToSurface = min(length(viewPosition), range*3.0);
         if (distanceToSurface <= start) return scene;
         vec3 direction = normalize(viewPosition);
         int dimensionSamples = VOLUMETRIC_SAMPLES;
         float stepLength = (distanceToSurface-start) / float(dimensionSamples);
         float transmission = 1.0;
         vec3 scattering = vec3(0.0);
         vec3 radiance = pow(max(fogTint,vec3(0.0)),vec3(2.2));
         float sampleOffset=vvVolumeSampleOffset();
         for (int i=0; i<dimensionSamples; i++) {
            float distance = start + (float(i)+sampleOffset)*stepLength;
            vec3 world = feet2world(view2feet(direction*distance));
            // Slowly moving, world-anchored density volumes: no screen-space overlay.
            float noise = vvFogNoise(world*0.035 + vec3(frameTimeCounter*0.007,0.0,0.0));
            float density = mix(0.55,1.45,noise);
            #ifdef THE_END
               density *= 0.8*(0.7 + 0.3*exp(-abs(world.y-64.0)/48.0));
            #endif
            #ifdef THE_SIFT
               // Dense low mist and lighter high-air wisps, anchored to world height.
               density *= clamp(exp(-(world.y-SIFT_MIST_HEIGHT)/56.0),0.25,1.5);
            #endif
            float segment = exp(-stepLength*density*FOG_DENSITY*DIMENSION_FOG_STRENGTH / max(range*falloff,1.0));
            vec3 localRadiance = radiance;
#if defined THE_END && defined END_FLASH_SKY
            // Native flashes illuminate mist only, without a sky sprite or rift.
            float flash = max(endFlashIntensity,0.0)*END_FLASH_STRENGTH;
            localRadiance += vec3(0.65,0.22,1.0)*flash*0.75;
#endif
            scattering += transmission*(1.0-segment)*localRadiance;
            transmission *= segment;
            if (transmission < 0.005) break; // Opaque haze: farther samples contribute negligibly.
         }
         return scene*transmission + scattering;
      #endif
   #endif
   return scene;
}

vec3 vvSiftSky(vec3 direction) {
   float ribbon = 0.5+0.5*sin(direction.x*3.0+direction.z*4.0+frameTimeCounter*0.015);
   vec3 pastel = mix(vec3(0.3,0.64,0.55),vec3(0.72,0.44,0.53),ribbon);
   float horizon = 1.0-smoothstep(0.0,0.65,abs(direction.y));
   vec3 daySky = mix(pastel,vec3(0.72,0.8,0.68),horizon*0.65);
#ifdef THE_SIFT
   vec3 nightSky = mix(vec3(0.012,0.025,0.075),vec3(0.04,0.075,0.17),horizon);
   daySky = mix(daySky,nightSky,siftNightWeight(float(worldTime)));
#endif
   return daySky*SIFT_SKY_GLOW;
}
// Camera-facing planes give motes the flat square silhouette of game particles.
float vvPlaneMote(vec3 origin, vec3 direction, vec3 center, float radius, float range) {
   vec3 normal = normalize(view2eye(vec3(0.0,0.0,-1.0)));
   float denominator = dot(direction,normal);
   if (abs(denominator) < 0.00001) return 0.0;
   float distance = dot(center-origin,normal)/denominator;
   if (distance <= 0.5 || distance >= range) return 0.0;
   vec3 offset = origin+direction*distance-center;
   vec3 right = normalize(view2eye(vec3(1.0,0.0,0.0)));
   vec3 up = normalize(view2eye(vec3(0.0,1.0,0.0)));
   vec2 local = abs(vec2(dot(offset,right),dot(offset,up)));
   return 1.0-smoothstep(radius*0.85,radius,max(local.x,local.y));
}
vec3 vvSiftAtmosphere(vec3 viewPosition) {
   vec3 result = vec3(0.0);
#if COLOR_GRADING == 1 && defined THE_SIFT && VOLUMETRIC_SAMPLES > 0
   if (isEyeInWater != 0) return result;
   float night = siftNightWeight(float(worldTime));
   float range = min(length(viewPosition),128.0);
   vec3 direction = normalize(viewPosition);
   vec3 worldOrigin = feet2world(view2feet(vec3(0.0)));
   vec3 worldDirection = normalize(view2eye(direction));
   int siftSamples = VOLUMETRIC_SAMPLES;
   float stepLength = range/float(siftSamples);
   vec3 shadowFootprint=vvVolumetricShadowFootprint(worldDirection*stepLength);
   vec3 previousCell = vec3(1e20);
   vec3 siftRayRadiance = vec3(0.0);
   float sampleOffset=vvVolumeSampleOffset();
   for (int i=0;i<siftSamples;++i) {
      float distance = (float(i)+sampleOffset)*stepLength;
      vec3 world = worldOrigin+worldDirection*distance;
      // Drifting projected cloud openings keep thin shafts parallel along their length.
      vec3 axis = normalize(vec3(-0.45,1.0,0.25));
      vec2 column = vec2(world.x+0.45*world.y,world.z-0.25*world.y);
      vec2 drift = vec2(frameTimeCounter*0.28,frameTimeCounter*0.13);
      vec2 movingColumn = column+drift;
      float stripe = 0.5+0.5*sin(movingColumn.x*0.65+sin(movingColumn.y*0.12)*0.65);
      vec2 columnStep=vec2(worldDirection.x+0.45*worldDirection.y,worldDirection.z-0.25*worldDirection.y)*stepLength;
      float stripeWidth=min(0.12,0.25*abs(columnStep.x*0.65+columnStep.y*0.078));
      float core = smoothstep(0.965-stripeWidth,0.998+stripeWidth,stripe);
      float fringe = smoothstep(0.90-stripeWidth,0.985+stripeWidth,stripe)*0.055;
      float cloud = vvFogNoise(vec3((column+drift*1.7)*0.045,0.0));
      float cloudOpening = smoothstep(0.25,0.72,cloud);
      float beams = (core+fringe)*mix(0.08,1.0,cloudOpening);
      float visibility = 1.0;
#ifdef ENABLE_SHADOWS
      vec2 shadow=vvVolumetricSunVisibility(world,shadowFootprint);
      visibility=shadow.x+shadow.y;
#endif
      float phase = 0.7+0.3*pow(max(dot(worldDirection,axis),0.0),3.0);
      siftRayRadiance += mix(vec3(0.95,0.62,0.48),vec3(0.28,0.4,0.65),night)*beams*visibility*phase*SIFT_LIGHT_SHAFTS*stepLength*0.025*exp(-distance/80.0);
      // Analytic luminous motes; terminate at scene depth rather than drawing over terrain.
      vec3 cell = floor(world/8.0);
      float hash = fract(sin(dot(cell,vec3(13.1,71.7,29.3)))*43758.5453);
      vec3 mote = (cell+vec3(0.2+hash*0.6,0.5+0.2*sin(frameTimeCounter*0.25+hash*20.0),0.8-hash*0.6))*8.0;
      float along = dot(mote-worldOrigin,worldDirection);
      float spark = vvPlaneMote(worldOrigin,worldDirection,mote,0.055,range);
      if (any(notEqual(cell,previousCell)) && along > 1.0 && along < range && hash > mix(0.45,0.05,night))
         result += mix(mix(vec3(0.4,1.0,0.85),vec3(1.0,0.6,0.85),hash),vec3(1.0),night)*mix(1.0,3.0,night)*spark*SIFT_MOTES*exp(-along/48.0);
      previousCell = cell;
   }
   result += siftRayRadiance/(vec3(1.0)+siftRayRadiance/0.9);
#endif
   return result;
}

// Integrate only the water segment of the camera ray. Low uses homogeneous fog.
// Keep the biome hue visible in shallow water without an opaque surface layer.
// This tints transmission; reflected sky and celestial highlights retain their colors.
