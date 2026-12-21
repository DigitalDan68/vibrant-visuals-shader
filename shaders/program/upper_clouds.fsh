#include "/shader.h"

uniform sampler2D colortex0;
varying vec2 texUV;

#if defined ENABLE_SKY && UPPER_CLOUD_LAYERS > 0
uniform sampler2D depthtex0, depthtex1;
uniform vec3 skyColor, fogColor, sunPosition;
uniform float rainStrength, frameTimeCounter;
uniform int isEyeInWater;

#include "/common/transformations.glsl"
#include "/common/screen_depth.glsl"
#include "/common/dry_biome_fog.glsl"
#include "/common/upper_clouds.glsl"
#endif

void main() {
   /* RENDERTARGETS:0 */
   vec4 scene = texture2D(colortex0, texUV);
   #if defined ENABLE_SKY && UPPER_CLOUD_LAYERS > 0
      if (isEyeInWater != 1) {
         float depth = texture2D(depthtex0, texUV).r;
         vec3 viewPosition = screen2view(texUV, depth < 1.0 ? depth : 0.999);
         float limit = depth < 1.0 ? length(viewPosition) : upperCloudRange;
         #ifdef DISTANT_HORIZONS
            float distantDepth = texture2D(dhDepthTex0, texUV).r;
            if (distantDepth < 1.0) limit = min(limit, length(distantViewPosition(texUV, distantDepth)));
         #endif
         vec3 ray = normalize(view2eye(viewPosition));
         vec3 origin = feet2world(view2feet(vec3(0.0)));
         float daylight = smoothstep(-0.12, 0.19, normalize(view2eye(sunPosition)).y);
         vec4 clouds = upperCloudLayers(origin, ray, skyColor, daylight, rainStrength, frameTimeCounter, limit);
         if (clouds.a > 0.0) {
            vec3 dust = vvDryBiomeFogColor(mix(fogColor, skyColor, 0.35));
            clouds.rgb = mix(clouds.rgb, dust * clouds.a, clamp(vvDryBiomeDust, 0.0, 1.0) * 0.97);
            scene.rgb = scene.rgb * (1.0 - clouds.a) + clouds.rgb;
         }
      }
   #endif
   gl_FragData[0] = scene;
}
