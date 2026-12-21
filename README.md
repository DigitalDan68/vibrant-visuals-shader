# DigitalDan's Vibrant Visuals Shader

An unofficial shader pack for Minecraft Java Edition, inspired by the atmosphere and lighting of Bedrock Edition. It adds reflective water, pixel-aligned shadows, layered clouds, and biome-specific fog while keeping Minecraft's blocky look.

[Download v2.0.0 for Minecraft 26.4.1](https://github.com/DigitalDan68/vibrant-visuals-shader/releases/tag/v2.0.0) · [Report an issue](https://github.com/DigitalDan68/vibrant-visuals-shader/issues)

![Mountain cliffs and layered clouds reflected in a turquoise lake](docs/screenshots/mountain-lake.png)

Captured in Minecraft Java 26.4.1. [See the screenshot gallery](docs/screenshots.md)

## Features

- Hard, block-aligned shadows with colored glass transmission. The Overworld's sun and moon shadows step every 20 ticks by default. The interval is adjustable.
- Offset 3D clouds, a warm sunrise halo, and biome-specific fog, including pale blue Warped Forest fog.
- Water reflections, depth-dependent color, underwater refraction, animated caustics, and light shafts.
- Integrated materials with support for labPBR texture packs, selective emissive details, bloom, exposure, and ambient occlusion.
- Overworld, Nether, and End lighting, with optional Distant Horizons, Particle Rain, The Sift, and LambDynamicLights integration.

## Installation

1. Set up Minecraft Java **26.4.1** with **Fabric**, **Iris**, and **Sodium**. The v2.0.0 test setup used **Vulkan**, **Iris 1.12.5**, and **Sodium 0.9.4**.
2. Download `Vibrant-Visuals-Shader-2.0.0.zip` and put the ZIP in your instance's `shaderpacks` folder. [v2.0.0 downloads](https://github.com/DigitalDan68/vibrant-visuals-shader/releases/tag/v2.0.0)
3. Open **Options → Video Settings → Shader Packs** and select the ZIP. Open **Shader Pack Settings** to adjust clouds, shadows, and the other effects.

For Minecraft **26.3** on **OpenGL 4.3**, use the earlier shader release. [v1.1.4](https://github.com/DigitalDan68/vibrant-visuals-shader/releases/tag/v1.1.4)

The optional companion resource pack targets Minecraft 26.3 and requires LambDynamicLights for its lighting rules. [Companion pack documentation](companion-resourcepack/README.txt) · [Companion pack download](https://github.com/DigitalDan68/vibrant-visuals-shader/releases/download/v1.0.0/Vibrant.Visuals.Dynamic.Lights.v1.0.0.zip)

## Support and credits

For rendering issues, include your Minecraft, Iris, and Sodium versions, graphics backend, GPU, shader settings, and steps to reproduce. [Testing guide](docs/testing.md) · [GitHub Issues](https://github.com/DigitalDan68/vibrant-visuals-shader/issues)

DigitalDan68 maintains this fork of **Miniature shader** by **ukrech (Mateus A. Kreuch)**. Generative AI contributed shader code, documentation, and test tooling to the 2.0 renderer rewrite. [Original project](https://github.com/mateuskreuch/minecraft-miniature-shader) · [MIT code license](LICENSE)

Minecraft texture credits are separate from the shader code license. [Water and caustics](shaders/textures/WATER_ASSET_SOURCE.md) · [Particle Rain reference](shaders/textures/PARTICLE_RAIN_SOURCE.md) · [Animated emission reference](shaders/textures/ANIMATED_EMISSION_SOURCE.md) · [Publishing notes](docs/publishing.md)

DigitalDan's Vibrant Visuals Shader is an independent project unaffiliated with Mojang or Microsoft.
