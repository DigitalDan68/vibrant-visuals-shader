#include "/common/dry_biome_fog.glsl"
#include "/common/water_optics.glsl"
uniform sampler2D waterCausticTex;
uniform sampler2D colortex2;
uniform sampler2D colortex4;
uniform float viewWidth, viewHeight, frameTimeCounter;
uniform ivec2 eyeBrightnessSmooth;
uniform float nightVision;
uniform vec3 skyColor, sunPosition;
#ifndef THE_NETHER
uniform vec3 fogColor;
#endif
uniform float rainStrength;
uniform float thunderStrength;
#if defined OVERWORLD || defined THE_SIFT
uniform int worldTime;
#endif
uniform float blindness, darknessFactor;
#if defined ENABLE_SHADOWS && (defined OVERWORLD || defined THE_SIFT)
uniform sampler2D shadowtex1;
flat varying vec4 shadowMapping;
#include "/common/shadow_projection.glsl"
#endif

#include "/common/screen_depth.glsl"
#include "/common/screen_occlusion.glsl"
#include "/common/color_grade.glsl"
#include "/common/volume_shadow.glsl"
#include "/common/volume_air.glsl"
#include "/common/dimension_atmosphere.glsl"
#include "/common/volume_water.glsl"
