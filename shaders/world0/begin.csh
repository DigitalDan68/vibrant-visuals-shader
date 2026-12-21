#version 430
#define OVERWORLD
#include "/shader.h"

layout(local_size_x = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);

#if SHADOW_UPDATE_TICKS > 0
layout(rgba32f) uniform image2D shadowCadenceImage;
uniform int worldTime;
uniform int worldDay;
uniform float shadowAngle;
uniform float sunAngle;
#endif

void main() {
   #if SHADOW_UPDATE_TICKS > 0
      float bucket = float(worldTime / SHADOW_UPDATE_TICKS);
      // Record which light is active as well as the day. Dawn and dusk
      // should switch light sources even if that happens inside a bucket.
      float dayAndLight = (float(worldDay) + 1.0) * (sunAngle < 0.5 ? 1.0 : -1.0);
      vec4 previous = imageLoad(shadowCadenceImage, ivec2(0));
      if (previous.z != bucket || previous.w != dayAndLight || dot(previous.xy, previous.xy) < 0.5) {
         float turn = TAU * (0.25 - shadowAngle);
         imageStore(shadowCadenceImage, ivec2(0), vec4(cos(turn), sin(turn), bucket, dayAndLight));
      }
   #endif
}
