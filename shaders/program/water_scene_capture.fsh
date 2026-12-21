#include "/shader.h"

uniform sampler2D colortex0;
uniform sampler2D colortex12;
uniform int isEyeInWater;
varying vec2 texUV;

void main() {
   /* RENDERTARGETS:8 */
   gl_FragData[0] = vec4(0.0);
   if (isEyeInWater != 1) return;

   // Store premultiplied validity so bilinear samples can recover scene
   // radiance at the edge of the opaque hand without blending its color.
   ivec2 size = textureSize(colortex0, 0);
   ivec2 first = ivec2(floor(texUV * vec2(size) - 0.5));
   vec4 sum = vec4(0.0);
   for (int i = 0; i < 4; ++i) {
      ivec2 pixel = clamp(first + ivec2(i % 2, i / 2), ivec2(0), size - 1);
      if (texelFetch(colortex12, pixel, 0).a >= -2.5)
         sum += vec4(texelFetch(colortex0, pixel, 0).rgb, 1.0);
   }
   gl_FragData[0] = sum * 0.25;
}
