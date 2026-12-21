#ifdef THE_NETHER
uniform float vvWarpedForest;

vec3 netherBiomeFogColor(vec3 nativeColor) {
   // Lift the warped wart block's teal toward a lighter atmospheric blue.
   return mix(nativeColor, vec3(0.18, 0.58, 0.63), clamp(vvWarpedForest, 0.0, 1.0));
}
#endif
