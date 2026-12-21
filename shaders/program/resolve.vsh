#include "/shader.h"

varying vec2 texUV;
#ifdef ENABLE_SHADOWS
   uniform vec3 cameraPosition;
   flat varying vec4 shadowMapping;
   #include "/common/shadow_projection.glsl"
#endif

void main() {
   gl_Position = ftransform();
   texUV = gl_MultiTexCoord0.st;
   #ifdef ENABLE_SHADOWS
      shadowMapping = shadowMappingParameters(cameraPosition);
   #endif
}
