#define GBUFFERS_SKYBASIC

#include "/shader.h"

uniform float viewHeight;
uniform float viewWidth;
uniform vec3 fogColor;
uniform vec3 skyColor;
uniform int isEyeInWater;
#if defined OVERWORLD && defined ENABLE_SKY && UPPER_CLOUD_LAYERS > 0
uniform vec3 sunPosition;
uniform float frameTimeCounter;
uniform float rainStrength;
#endif

varying float fogMix;
varying vec4 color;

#include "/common/math.glsl"
#include "/common/dry_biome_fog.glsl"
#include "/common/transformations.glsl"
#include "/common/upper_clouds.glsl"

void main() {
	vec4 color = color;
   color.rgb=vvBiomeAtmosphereColor(color.rgb,1.0);

	vec2 uv = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
	vec3 screenPos = normalize(screen2view(uv, 0.999));
	float upDot = dot(screenPos, gbufferModelView[1].xyz);

	vec3 airHorizon = isEyeInWater == 1 ? mix(skyColor,vec3(max(skyColor.r,max(skyColor.g,skyColor.b))),0.35) : vvBiomeAtmosphereColor(fogColor,0.0);
	color.rgb = mix(color.rgb, airHorizon, max(fogMix, fogify(max(upDot, 0.0), 0.05)));

#if defined OVERWORLD && defined ENABLE_SKY && UPPER_CLOUD_LAYERS > 0
   // The pre-water capture uses this sky before the depth-aware cloud pass.
   if (isEyeInWater == 1) {
      float daylight = smoothstep(-0.12, 0.19, normalize(view2eye(sunPosition)).y);
      vec4 clouds = upperCloudLayers(feet2world(view2feet(vec3(0.0))), view2eye(screenPos),
                                    skyColor, daylight, rainStrength, frameTimeCounter, upperCloudRange);
      color.rgb = color.rgb * (1.0 - clouds.a) + clouds.rgb;
   }
#endif

#ifdef OVERWORLD
   // Dense dust obscures the sky just as it obscures distant cloud geometry.
   if (isEyeInWater == 0)
      color.rgb = mix(color.rgb,vvDryBiomeFogColor(mix(fogColor,skyColor,0.35)),clamp(vvDryBiomeDust,0.0,1.0)*0.97);
#endif
   gl_FragData[0] = color;
}
