# Vibrant Visuals Shader

![Vibrant Visuals Shader: reflective water beneath a forest waterfall](README_IMG.png)

Vibrant Visuals Shader brings a Bedrock-inspired atmosphere to Minecraft Java Edition while keeping Minecraft's pixel style. It combines colorful biome skies, reflective water, animated caustics, volumetric fog, and glowing materials, with settings that let you shape the look and choose your performance level.

This is a fork of Miniature shader by ukrech, maintained by DigitalDan68. Version **2.0.0** targets Minecraft Java **26.4.1**. [GitHub release](https://github.com/DigitalDan68/vibrant-visuals-shader/releases/tag/v2.0.0) · [Original Miniature shader](https://github.com/mateuskreuch/minecraft-miniature-shader)

## Features

### Water

- Animated Bedrock water normal textures with pixel-style waves, reflections, and sun and moon glints.
- Turquoise depth coloring with absorption and scattering controls for CDOM, chlorophyll, suspended sediment, and biome tint.
- Underwater refraction with a textured overhead viewing window and subtle underside reflections.
- Animated Bedrock caustics aligned to Minecraft's 16×16 block pixel grid, with adjustable scale, strength, animation speed, and contrast.
- Underwater sunlight shafts that respond to water murkiness and fade out by 30 blocks.
- Separate water and atmospheric volumetric quality settings, each supporting up to 128 samples.
- Improved underwater visibility with Conduit Power and Night Vision.

### Atmosphere and weather

- Biome-specific sky and fog colors with direct cross-dissolve transitions.
- Sandy deserts, orange Badlands and Savannas, dark green swamps, aquamarine jungles, cool snowy biomes, dense gray Pale Garden fog, and lighter blue Warped Forest fog.
- Dense sandy storm fog and square wind-blown particles in desert and Badlands biomes. Thunderstorms increase wind speed; rain uses fewer particles.
- Savanna weather darkens the sky without sandy storm fog or particles.
- Height fog, atmospheric light shafts, twilight rays, and adjustable weather opacity.
- Offset 3D upper cloud layers with shaded faces and a bluer tint at higher altitudes.
- Cave sunlight and moonlight shafts with soft shadow sampling and a gradual depth fade. Moon rays use one quarter of daytime strength.
- Filtered volumetric shadow sampling and stratified integration across air, water, and dimension fog.
- Particle Rain support for rain sprites generated from the stock rain texture.
- Distant Horizons support for distant terrain and water, with cloud compatibility.

### Lighting and materials

- Hard directional shadows aligned to Minecraft's 16-pixel block grid, with optional temporal stabilization and a configurable detail range defaulting to 128 blocks.
- Overworld sun and moon shadows update every 20 ticks by default, with an adjustable interval and a real-time mode.
- Colored stained-glass and translucent-ice shadows, plus optional cloud shadows. Cloud shadow strength defaults to zero.
- Screen-space reflections for supported blocks, glass, and water.
- Integrated PBR materials with specular capped at 25%, including metallic rail sections and minecarts.
- Resource-pack normal and specular maps can override the integrated material defaults.
- Selective emission for lantern interiors, torch tips, glow lichen highlights, sculk and shrieker flecks, berry-bearing vines and glow berry items, End Crystal cores, crying obsidian cracks, vault light panels, Creaking eyes, and activated Creaking hearts.
- Frame-based native animation masks: changing texels glow as they brighten, while static texture details stay unlit. Authored resource-pack emission maps retain priority.
- Better Nether Portals support, including horizontal portals, restrained surface emission, and stronger bloom.
- Bloom, ambient occlusion, exposure controls, and adjustable color grading.
- Support for Darkness, Blindness, Night Vision, and Nausea visual effects.
- Optional glowing ores and waxed-block highlighting.

### Dimensions and customization

- Overworld, Nether, End, and The Sift support.
- Stars against a black End sky, with Enderman-purple flashes that illuminate a gradient rising from the void.
- Configurable Nether and End fog and ambient lighting, plus End sky glow.
- The Sift's own sky palette, mist, ambient glow, light shafts, and atmospheric motes.
- Separate controls for materials, lighting, water, atmosphere, dimensions, and performance.
- LambDynamicLights compatibility and an optional companion resource pack for enchanted items, custom emitters, and supported emissive mobs.

## Installation

### Shader pack

1. Set up **Minecraft Java 26.4.1** with **Fabric**, **Iris**, and **Sodium**. Distant Horizons is optional for distant terrain rendering.
2. Download `Vibrant-Visuals-Shader-2.0.0.zip` from [v2.0.0](https://github.com/DigitalDan68/vibrant-visuals-shader/releases/tag/v2.0.0).
3. Place the ZIP in your instance's `shaderpacks` folder. Keep it zipped.
4. Launch Minecraft, open **Options → Video Settings → Shader Packs**, and select the shader.
5. Open the shader settings to adjust individual features and sample counts.

In Prism Launcher, right-click your instance and open its Minecraft folder to find `shaderpacks`. The shader ZIP must contain the `shaders` folder directly at its root.

### Optional Dynamic Lights resource pack

1. Install **LambDynamicLights** for your Minecraft version.
2. Download the optional companion ZIP for Minecraft 26.3. [Dynamic Lights v1.0.0](https://github.com/DigitalDan68/vibrant-visuals-shader/releases/download/v1.0.0/Vibrant.Visuals.Dynamic.Lights.v1.0.0.zip)
3. Place it in your instance's `resourcepacks` folder and enable it in Minecraft's Resource Packs menu.
4. Enable **LambDynamicLights Compatibility** under the shader's **Lighting** settings.

The companion pack targets Minecraft 26.3. Its mob rules apply to entire species; see [its README](companion-resourcepack/README.txt) for details. Dynamic lighting comes from LambDynamicLights; the shader retains emissive textures and bloom.

## Compatibility

Version 2.0.0 was tested on Minecraft 26.4.1 with **Vulkan**, **Iris 1.12.5**, and **Sodium 0.9.4**. For Minecraft 26.3 on **OpenGL 4.3**, use [v1.1.4](https://github.com/DigitalDan68/vibrant-visuals-shader/releases/tag/v1.1.4).

Caustics through underwater glass enclosures are not currently supported. The Sift's atmosphere applies when the corresponding dimension mod is installed.

## Credits

Original Miniature shader by **ukrech (Mateus A. Kreuch)**. Fork maintained by **DigitalDan68**. The original MIT license and copyright notice are retained in [LICENSE](LICENSE), and the original README is preserved in [README_ORIGINAL.md](README_ORIGINAL.md).

Minecraft water asset origins are documented in [WATER_ASSET_SOURCE.md](shaders/textures/WATER_ASSET_SOURCE.md). This is not an official Mojang or Microsoft shader pack.

## Disclaimer 

This Shader fork heavily relies on Generative AI (Codex) for code. I'm not the best programmer but plan on learning as time goes on. I really want this shader to just exist and this was my way of getting it here. Thank you for your understanding.  

### Texture compatibility

Particle Rain sprite matching and the integrated animated-emission envelopes target the stock Minecraft textures. Resource packs that replace those textures may need matching references or authored emission maps.
