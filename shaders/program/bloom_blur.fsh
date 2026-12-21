#include "/shader.h"
uniform sampler2D colortex4;
uniform float viewWidth, viewHeight;
varying vec2 texUV;
void main() {
   vec3 light = vec3(0.0);
#if COLOR_GRADING == 1
   if (BLOOM_STRENGTH > 0.0) {
      #ifdef BLOOM_VERTICAL
         vec2 radius = vec2(0.0, 2.0 / viewHeight) * BLOOM_RADIUS;
      #else
         vec2 radius = vec2(2.0 / viewWidth, 0.0) * BLOOM_RADIUS;
      #endif
      for (int x=-2;x<=2;++x) {
         float weight = x == 0 ? 1.0 : (abs(x) == 1 ? 0.60653066 : 0.13533528);
         light += texture2D(colortex4, clamp(texUV + float(x) * radius, 0.0, 1.0)).rgb * weight;
      }
      light /= 2.48373188;
   }
#endif
   /* DRAWBUFFERS:4 */
   gl_FragData[0] = vec4(light,1.0);
}
