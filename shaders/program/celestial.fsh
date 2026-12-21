#include "/shader.h"
uniform sampler2D gtexture;
uniform vec3 sunPosition;
uniform vec3 upPosition;
uniform float rainStrength;
#if defined OVERWORLD && defined ENABLE_SKY && UPPER_CLOUD_LAYERS > 0
uniform vec3 skyColor;
uniform float frameTimeCounter;
uniform int isEyeInWater;
#include "/common/transformations.glsl"
#include "/common/upper_clouds.glsl"
#endif
varying vec2 texUV;
varying vec4 celestialColor;
varying vec3 celestialViewPosition;
void main() {
   vec4 sprite = texture2D(gtexture,texUV)*celestialColor;
   if (sprite.a < 0.001) discard;
#if COLOR_GRADING == 1
   // The native sun sprite is display-white, so the scene bloom threshold barely
   // captures it. Supply a sun-only HDR emitter before bloom extraction.
   float alignment = dot(normalize(celestialViewPosition),normalize(sunPosition));
   float sun = smoothstep(0.8,0.95,alignment);
   float elevation = abs(dot(normalize(sunPosition), normalize(upPosition)));
   float sunIntensity = mix(4.25, 5.0, smoothstep(0.02, 0.30, elevation));
   float emission = 1.0 + sun * SUN_BLOOM_STRENGTH * sunIntensity * (1.0-rainStrength);
   sprite.rgb = pow(pow(max(sprite.rgb,vec3(0.0)),vec3(2.2))*emission,vec3(1.0/2.2));
#endif
   #if defined OVERWORLD && defined ENABLE_SKY && UPPER_CLOUD_LAYERS > 0
      if (isEyeInWater == 1) {
         float daylight = smoothstep(-0.12, 0.19, normalize(view2eye(sunPosition)).y);
         vec3 ray = normalize(view2eye(celestialViewPosition));
         vec4 clouds = upperCloudLayers(feet2world(view2feet(vec3(0.0))), ray,
                                       skyColor, daylight, rainStrength, frameTimeCounter, upperCloudRange);
         sprite.a *= 1.0 - clouds.a;
      }
   #endif
   /* DRAWBUFFERS:0 */
   gl_FragData[0] = sprite;
}
