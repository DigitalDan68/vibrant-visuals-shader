#if defined OVERWORLD && defined ENABLE_SKY && UPPER_CLOUD_LAYERS > 0
uniform sampler2D cloudShadowTex;
uniform float cloudHeight;

const float upperCloudRange = 1700.0;
const float upperCloudTile = 12.0;
const float upperCloudThickness = 5.0;

// Trace only the part of the ray inside the slab, crossing whole texture cells.
// Return opacity, hit distance and the light level of the face that was hit.
vec3 traceUpperCloud(vec2 origin, vec2 ray, vec2 size, float entry, float exit, float faceLight) {
   float start = min(entry + 0.001, mix(entry, exit, 0.5));
   vec2 first = origin + ray * start;
   vec2 cell = floor(first);
   vec2 positive = step(vec2(0.0), ray);
   vec2 stride = 1.0 / max(abs(ray), vec2(1e-8));
   vec2 next = start + mix(fract(first), 1.0 - fract(first), positive) * stride;
   vec2 direction = 2.0 * positive - 1.0;

   // The maximum diagonal through 1700 blocks crosses fewer than 204 cells.
   for (int i = 0; i < 204; ++i) {
      float mask = texelFetch(cloudShadowTex, ivec2(mod(cell, size)), 0).a;
      if (mask > 0.0) return vec3(mask, entry, faceLight);

      entry = min(next.x, next.y);
      if (entry >= exit) break;
      faceLight = next.x <= next.y ? 0.92 : 0.86;
      vec2 crossed = vec2(lessThanEqual(next, next.yx));
      cell += direction * crossed;
      next += stride * crossed;
   }
   return vec3(0.0);
}

// Premultiplied display color and coverage, ordered from far to near.
vec4 upperCloudLayers(vec3 origin, vec3 ray, vec3 sky, float daylight, float weather, float elapsed, float limit) {
   if (!(abs(cloudHeight) < 4096.0)) return vec4(0.0);
   limit = min(limit, upperCloudRange);
   float vertical = max(abs(ray.y), 1e-6);
   float inverseY = (ray.y < 0.0 ? -1.0 : 1.0) / vertical;
   vec2 imageSize = vec2(textureSize(cloudShadowTex, 0));
   vec4 clouds = vec4(0.0);
   vec3 whiteCloud = mix(vec3(0.17, 0.20, 0.30), vec3(0.99, 0.98, 0.96), daylight);
   vec3 blueCloud = mix(vec3(0.10, 0.18, 0.36), vec3(0.56, 0.72, 0.98), daylight);

   for (int i = 0; i < UPPER_CLOUD_LAYERS; ++i) {
      int layer = ray.y >= 0.0 ? UPPER_CLOUD_LAYERS - i : i + 1;
      float altitude = float(layer);
      float bottom = cloudHeight + 42.0 * altitude - origin.y;
      float top = bottom + upperCloudThickness;
      float entry = max(min(bottom * inverseY, top * inverseY), 0.0);
      float exit = min(max(bottom * inverseY, top * inverseY), limit);
      if (entry >= exit) continue;

      vec2 offset = vec2(173.0, -249.0) * altitude + vec2(61.0, 97.0) * altitude * altitude;
      vec2 wind = vec2(0.54 + 0.13 * altitude, 0.07 * altitude) * elapsed;
      vec2 gridOrigin = mod((origin.xz + offset + wind) / upperCloudTile, imageSize);
      float faceLight = entry <= 0.0 ? 0.92 : (ray.y > 0.0 ? 0.80 : 1.0);
      vec3 hit = traceUpperCloud(gridOrigin, ray.xz / upperCloudTile, imageSize, entry, exit, faceLight);
      if (hit.x <= 0.0) continue;

      float distanceFade = 1.0 - smoothstep(800.0, upperCloudRange, hit.y);
      float opacity = hit.x * (0.83 - 0.13 * altitude) * distanceFade;
      vec3 color = mix(whiteCloud, blueCloud, 0.12 + 0.19 * altitude);
      color = mix(color * hit.z, sky, 0.18 + 0.30 * weather);
      clouds = vec4(color * opacity, opacity) + clouds * (1.0 - opacity);
   }
   return clouds;
}
#endif
