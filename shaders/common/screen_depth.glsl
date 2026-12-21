#ifdef DISTANT_HORIZONS
   uniform sampler2D dhDepthTex0;
   uniform sampler2D dhDepthTex1;
   uniform mat4 dhProjectionInverse;

   vec3 distantViewPosition(vec2 uv, float depth) {
      vec4 view = dhProjectionInverse * vec4(screen2ndc(vec3(uv, depth)), 1.0);
      return view.xyz / view.w;
   }
#endif

vec3 opaqueViewPosition(vec2 uv, float depth) {
   if (depth < 1.0) return screen2view(uv, depth);
   #ifdef DISTANT_HORIZONS
      float lodDepth = texture2D(dhDepthTex1, uv).x;
      if (lodDepth < 1.0) return distantViewPosition(uv, lodDepth);
   #endif
   return normalize(screen2view(uv, 0.999)) * 96.0;
}

vec3 vvOpaquePosition(vec2 uv) {
   return opaqueViewPosition(uv, texture2D(depthtex1, uv).r);
}
