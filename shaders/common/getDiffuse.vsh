float getDiffuse(float sunHeight, float skyLight, bool isThin) {
  vec3 lightPosition = shadowLightPosition;
  #if defined OVERWORLD && SHADOW_UPDATE_TICKS > 0
     lightPosition = eye2view(shadowWorldLight(shadowMapping, view2eye(shadowLightPosition)));
  #endif
        //  reduce under water
  return (isEyeInWater == 0 ? 1.0 : 0.5)
        //  reduce with fog
          * (1.0 - fogMix)
        //  reduce with rain strength
          * (1.0 - rainStrength)
        //  thin objects have constant diffuse
          * (isThin ? 0.75 : clamp(2.5*dot(normalize(gl_NormalMatrix * gl_Normal),
                                           normalize(lightPosition)), -0.3333, 1.0))
        // fade transition between night and day
          * clamp(0.1*abs(sunHeight) - 0.4453, 0.0, 1.0);
}
