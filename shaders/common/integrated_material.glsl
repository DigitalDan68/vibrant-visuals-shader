struct IntegratedMaterial {
   float roughness;
   float metal;
   float emission;
};

IntegratedMaterial readIntegratedMaterial(vec4 albedo) {
   float rough = 1.0;
   float metal = 0.0;
   float emit = 0.0;
   if (integratedId == 30001.0 || integratedId == 30002.0 || integratedId == 30005.0 || integratedId == 20013.0) {rough = 0.28;metal = 0.55*INTEGRATED_METALS;}
   if (integratedId == 20007.0 || integratedId == 20008.0 || integratedId == 42014.0 || integratedId == 10984.0) {rough = 0.28;metal = 0.55*INTEGRATED_METALS;}
   if ((integratedId >= 43101.0 && integratedId <= 43103.0) ||
       (integratedId >= 43111.0 && integratedId <= 43113.0)) {
      float oxidation = integratedId >= 43111.0 ? integratedId-43110.0 : integratedId-43100.0;
      rough = oxidation < 1.5 ? 0.45 : (oxidation < 2.5 ? 0.65 : 0.85);
      metal = (oxidation < 1.5 ? 0.35 : (oxidation < 2.5 ? 0.15 : 0.03))*INTEGRATED_METALS;
   }
   if (integratedId == 43003.0) {
      float copperFleck = max(smoothstep(0.06,0.18,albedo.r-albedo.b),
                              smoothstep(0.04,0.14,albedo.g-albedo.r));
      rough = mix(1.0,0.28,copperFleck);
      metal = 0.55*copperFleck*INTEGRATED_METALS;
   }
   if (integratedId == 30004.0) rough = 0.2;
   if (integratedId == 30010.0 || integratedId == 42020.0) rough = 0.35;
   if (integratedId >= 30020.0 && integratedId <= 30022.0) emit = PORTAL_EMISSION;
   if (integratedId == 20014.0 || integratedId == 20015.0) rough = 0.12;
   if (integratedId == 20003.0 || integratedId == 20005.0 || integratedId == 20006.0 ||
       (integratedId >= 20010.0 && integratedId <= 20012.0) || integratedId == 20017.0) rough = 0.7;
   float bright = max(albedo.r,max(albedo.g,albedo.b));
   if (integratedId >= 43120.0 && integratedId <= 43123.0) {
      float oxidation = integratedId-43120.0;
      rough = oxidation < 0.5 ? 0.28 : (oxidation < 1.5 ? 0.45 : (oxidation < 2.5 ? 0.65 : 0.85));
      metal = (oxidation < 0.5 ? 0.55 : (oxidation < 1.5 ? 0.35 : (oxidation < 2.5 ? 0.15 : 0.03)))*INTEGRATED_METALS;
      // Vanilla frame peaks at 227/255 red; panels start at 246/255.
      // Require bright warm/cream texels, not merely copper-colored ones.
      float bulbPanel = smoothstep(0.90,0.96,albedo.r)
                      * smoothstep(0.60,0.65,albedo.g)
                      * (1.0-smoothstep(0.01,0.06,albedo.g-albedo.r));
      emit = bulbPanel*1.5;
   }

   #ifndef GBUFFERS_TERRAIN
   if (integratedId == 40001.0) {
      // Include warm, weathered iron pixels; exclude green vines and red eyes.
      float vines = smoothstep(0.02,0.10,albedo.g-max(albedo.r,albedo.b));
      float eyes = smoothstep(0.20,0.40,albedo.r-max(albedo.g,albedo.b));
      float ironBody = (1.0-vines)*(1.0-eyes);
      metal = 0.20*ironBody*INTEGRATED_METALS;
      rough = mix(1.0,0.72,ironBody);
   }
   if (integratedId >= 41001.0 && integratedId <= 41005.0) {
      float metalPart = 1.0-smoothstep(0.06,0.18,bright-min(albedo.r,min(albedo.g,albedo.b)));
      if (integratedId == 41002.0 || integratedId == 41005.0)
         metalPart = smoothstep(0.12,0.28,albedo.g-albedo.b)*smoothstep(0.45,0.70,albedo.r);
      if (integratedId == 41003.0)
         metalPart = smoothstep(0.08,0.25,min(albedo.g,albedo.b)-albedo.r);
      metal = 0.50*metalPart*INTEGRATED_METALS;
      rough = mix(1.0,0.28,metalPart);
   }
   #endif
   if ((integratedId >= 42001.0 && integratedId <= 42014.0) || (integratedId >= 43111.0 && integratedId <= 43113.0)) emit = 1.0;
   float warmPixel = smoothstep(0.55,0.85,bright)*smoothstep(0.05,0.25,max(albedo.r,albedo.b)-albedo.g*0.7);
   if (integratedId == 30003.0) emit = smoothstep(0.55,0.9,bright);
   // Match the previous texture-shaped glow, with a gentler froglight bloom.
   if (integratedId >= 42009.0 && integratedId <= 42011.0) emit = 0.8*smoothstep(0.55,0.9,bright);
   if (integratedId == 10068.0 || integratedId == 10072.0 || integratedId == 10076.0) emit = 1.0;
   if (integratedId >= 10496.0 && integratedId <= 10984.0) emit = warmPixel;
   // Copper torch flames are green, unlike the warm-source fallback.
   if (integratedId == 10984.0)
      emit = max(warmPixel,smoothstep(0.30,0.65,albedo.g)*smoothstep(0.035,0.15,albedo.g-max(albedo.r,albedo.b)));
   // Soul flames include dark cyan embers below the warm-source cutoff.
   // Cyan separation keeps the brown logs and neutral ash non-emissive.
   if (integratedId == 10656.0)
      emit = max(warmPixel,smoothstep(0.03,0.12,min(albedo.g,albedo.b)-albedo.r)*smoothstep(0.12,0.35,bright));
   if (integratedId == 42016.0 || integratedId == 42017.0)
      emit=1.2*smoothstep(0.03,0.12,min(albedo.g,albedo.b)-albedo.r)*smoothstep(0.10,0.30,bright);
   if (integratedId == 42018.0) emit=1.5*step(0.9,pbrNormal.y);
   if (integratedId == 42015.0) {
      float yellowLichen = smoothstep(0.025,0.09,min(albedo.r,albedo.g)-albedo.b);
      emit = smoothstep(0.28,0.62,bright)*mix(0.12,0.85,yellowLichen);
   }
   // Torch caps occupy the small bright patch above the wooden handle.
   if (integratedId==10496.0 || integratedId==10528.0 || integratedId==10604.0 || integratedId==10984.0) {
      vec2 pixel=fract(texUV*vec2(textureSize(gtexture,0))/16.0)*16.0;
      float tip=(1.0-smoothstep(7.9,8.1,pixel.y))*smoothstep(4.9,5.1,pixel.y)
               *smoothstep(5.9,6.1,pixel.x)*(1.0-smoothstep(9.9,10.1,pixel.x));
      emit=max(emit,1.4*tip*smoothstep(0.25,0.65,bright));
   }
   if (integratedId==42019.0) {
      // Orange/yellow fruit only: green leaves and brown stems do not glow.
      float berry=smoothstep(0.08,0.25,albedo.r-albedo.b)
                 *smoothstep(0.025,0.12,albedo.r-albedo.g)
                 *smoothstep(0.48,0.75,albedo.r);
      emit=1.4*berry;
   }
   if (integratedId==42020.0) {
      float crack=smoothstep(0.035,0.14,min(albedo.r,albedo.b)-albedo.g)
                 *smoothstep(0.20,0.50,bright);
      emit=1.4*crack;
   }
   if (integratedId==42021.0 || integratedId==42022.0) {
      float warm=smoothstep(0.10,0.30,albedo.r-albedo.b)*smoothstep(0.45,0.75,albedo.r);
      float soul=smoothstep(0.07,0.20,min(albedo.g,albedo.b)-albedo.r)*smoothstep(0.40,0.72,bright);
      float ominousEye=smoothstep(0.12,0.30,albedo.r-max(albedo.g,albedo.b))*smoothstep(0.35,0.65,albedo.r);
      emit=1.4*(integratedId==42022.0 ? max(soul,ominousEye) : warm);
   }
   // Select saturated vein texels from the unlit texture, leaving dark bark intact.
   if (integratedId >= 43201.0 && integratedId <= 43215.0)
      emit = 1.5*(integratedId-43200.0)/15.0;
   if (integratedId == 43001.0)
      emit = smoothstep(0.32,0.55,albedo.r)*smoothstep(0.12,0.25,albedo.r-albedo.g);
   if (integratedId == 43002.0)
      emit = smoothstep(0.18,0.35,max(albedo.g,albedo.b))*smoothstep(0.07,0.16,min(albedo.g,albedo.b)-albedo.r);
   // Texture-anchored oxidation patches remain stable as the camera moves.
   float patchOxidation = 0.0;
   if (integratedId >= 43101.0 && integratedId <= 43102.0) patchOxidation = integratedId-43100.0;
   if (integratedId >= 43111.0 && integratedId <= 43112.0) patchOxidation = integratedId-43110.0;
   if (integratedId >= 43121.0 && integratedId <= 43122.0) patchOxidation = integratedId-43120.0;
   if (patchOxidation > 0.0) {
      vec2 copperTexel = floor(texUV*vec2(textureSize(gtexture,0)));
      float patchNoise = fract(sin(dot(copperTexel,vec2(12.9898,78.233)))*43758.5453);
      float copperWarmth = clamp((albedo.r-albedo.g)*2.0+0.5,0.0,1.0);
      // Exposed copper loses shine only on green patina; weathered stays noisy.
      float greenPatina = smoothstep(0.015,0.08,albedo.g-albedo.r);
      float metallicPatch = patchOxidation < 1.5 ? 1.0-greenPatina
                           : step(0.72,patchNoise*0.7+copperWarmth*0.3);
      rough = mix(1.0,patchOxidation < 1.5 ? 0.28 : 0.45,metallicPatch);
      metal = metallicPatch*(patchOxidation < 1.5 ? 0.55 : 0.22)*INTEGRATED_METALS;
   }
   // Lamp panels are rough luminous material, not reflective copper.
   // Apply after oxidation coverage so exposed panels cannot regain metal.
   if (integratedId >= 43120.0 && integratedId <= 43123.0) {
      float neutralCore = smoothstep(0.94,0.99,bright)
                        * (1.0-smoothstep(0.10,0.22,bright-min(albedo.r,min(albedo.g,albedo.b))));
      float panelCoverage = max(smoothstep(0.02,0.20,emit),neutralCore);
      emit = max(emit,neutralCore*1.5);
      metal *= 1.0-panelCoverage;
      rough = mix(rough,1.0,panelCoverage);
   }
   // Cut-copper seams use the darker texels of the internal texture.
   // Keep patina roughness; widen only the dividing-strip highlights.
   if (cutCopperSurface>0.5) {
      float strip = 1.0-smoothstep(0.61,0.68,bright);
      rough = max(rough,mix(rough,0.82,strip));
   }
   if (integratedId == 43601.0)
      emit = 1.5*smoothstep(0.35,0.65,albedo.r)*smoothstep(0.12,0.30,albedo.r-albedo.b);
   if (integratedId == 43602.0) {
      float neutralRail=1.0-smoothstep(0.06,0.18,bright-min(albedo.r,min(albedo.g,albedo.b)));
      float goldRail=smoothstep(0.68,0.82,albedo.g/max(albedo.r,0.001))*smoothstep(0.10,0.25,albedo.g-albedo.b);
      float railMetal=max(neutralRail,goldRail);
      rough=mix(1.0,0.36,railMetal);
      metal=railMetal*0.40*INTEGRATED_METALS;
   }
   if (integratedId == 40009.0) {
      float cartMetal=1.0-smoothstep(0.06,0.18,bright-min(albedo.r,min(albedo.g,albedo.b)));
      rough=mix(1.0,0.42,cartMetal);
      metal=cartMetal*0.25*INTEGRATED_METALS;
   }
   // Only colored lamp-interior texels emit; metal hardware stays shaded.
   if (integratedId == 42003.0)
      emit = smoothstep(0.60,0.80,albedo.r)*smoothstep(0.12,0.30,albedo.r-albedo.b);
   if (integratedId == 42001.0)
      emit = smoothstep(0.30,0.65,max(albedo.g,albedo.b))*smoothstep(0.05,0.18,min(albedo.g,albedo.b)-albedo.r);
   if (integratedId == 42014.0 || (integratedId >= 43111.0 && integratedId <= 43113.0))
   {
      float greenInterior=smoothstep(0.50,0.80,albedo.g)*smoothstep(0.025,0.12,albedo.g-max(albedo.r,albedo.b));
      float paleInterior=smoothstep(0.78,0.91,min(albedo.r,min(albedo.g,albedo.b)));
      emit=max(greenInterior,paleInterior);
      // Light panels are luminous glass, not reflective copper.
      float interior=smoothstep(0.05,0.30,emit);
      metal*=1.0-interior;
      rough=mix(rough,1.0,interior);
   }
   emit *= INTEGRATED_EMISSION;
   return IntegratedMaterial(rough, metal, emit);
}
