struct VisibleSurface {
   vec4 material;
   vec4 receiver;
   vec3 position;
   vec3 opaquePosition;
   float depth;
   float opaqueDepth;
   bool hand;
   bool sky;
   bool depthlessOverlay;
   bool water;
   bool distantWater;
   bool glass;
   bool pbr;
};

VisibleSurface readVisibleSurface(vec2 uv) {
   VisibleSurface surface;
   surface.material = texture2D(colortex7, uv);
   surface.receiver = texture2D(colortex12, uv);
   surface.depth = texture2D(depthtex0, uv).r;
   surface.opaqueDepth = texture2D(depthtex1, uv).r;
   surface.hand = surface.receiver.a < -2.5;
   surface.opaquePosition = opaqueViewPosition(uv, surface.opaqueDepth);
   surface.position = surface.depth == surface.opaqueDepth || surface.depth >= 1.0
                    ? surface.opaquePosition : screen2view(uv, surface.depth);
   surface.distantWater = abs(surface.material.z - 0.26) < 0.004;
   surface.water = surface.distantWater || abs(surface.material.z - 0.25) < 0.004;
   surface.glass = abs(surface.material.z - 0.6) < 0.01;
   surface.pbr = abs(surface.material.z - 0.75) < 0.01;
   bool noDepth = surface.depth >= 1.0;
   #ifdef DISTANT_HORIZONS
      float lod = texture2D(dhDepthTex0, uv).r;
      noDepth = noDepth && lod >= 1.0;
      if (lod < 1.0 && (surface.distantWater || surface.depth >= 1.0)) {
         vec3 lodPosition = distantViewPosition(uv, lod);
         if (surface.depth < 1.0 && surface.position.z > lodPosition.z + 0.05) {
            surface.water = false;
            surface.distantWater = false;
            surface.material.x = 0.0;
         } else {
            surface.position = lodPosition;
         }
      }
   #endif
   surface.sky = noDepth && surface.material.a <= 0.5;
   surface.depthlessOverlay = noDepth && !surface.sky;
   if (surface.water && isEyeInWater == 1) {
      vec3 normal = screen2ndc(texture2D(colortex6, uv).xyz);
      bool overhead = abs(normal.y) > 0.9 && view2eye(surface.position).y > 0.001;
      bool solid = surface.opaqueDepth < 1.0 && surface.depth >= surface.opaqueDepth - 0.000001;
      if (!overhead || solid) surface.water = false;
   }
   // Stop at the front of a translucent mob. For water the opaque
   // receiver still sets the end of the absorption path.
   if (!surface.water && !surface.hand && surface.receiver.a < -1.5 && surface.depth < 1.0)
      surface.opaquePosition = surface.position;
   return surface;
}
