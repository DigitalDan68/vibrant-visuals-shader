# Publishing on Modrinth

Use **DigitalDan's Vibrant Visuals Shader** as the project name and **Shader** as the project type. The tested v2.0.0 setup is Minecraft Java **26.4.1**, **Iris 1.12.5**, and **Sodium 0.9.4** on Vulkan. Use `2.0.0` as the version number and identify Iris as the shader loader. Link this repository as the source and issue tracker. [GitHub release and checksum](https://github.com/DigitalDan68/vibrant-visuals-shader/releases/tag/v2.0.0) · [Screenshot gallery](screenshots.md)

## Credits and disclosures

- **Derivative content.** Credit ukrech (Mateus A. Kreuch) and link the original Miniature shader. Keep its MIT notice in the upload. [Upstream repository](https://github.com/mateuskreuch/minecraft-miniature-shader) · [License](../LICENSE)
- **AI contribution.** Generative AI contributed shader code, documentation, and test tooling to the 2.0 renderer rewrite. Describe that contribution in the applicable disclosure and use representative in-game screenshots for the gallery. [Modrinth’s AI disclosure guidance](https://support.modrinth.com/en/articles/16551575-disclosure-and-usage-of-ai)
- **Bundled texture rights.** Confirm redistribution rights for the four Mojang-derived PNGs in `shaders/textures/` or replace them before submission. The shader's MIT license covers the code. Keep the texture credits with the version that uses them. [Water and caustics](../shaders/textures/WATER_ASSET_SOURCE.md) · [Particle Rain reference](../shaders/textures/PARTICLE_RAIN_SOURCE.md) · [Animated emission reference](../shaders/textures/ANIMATED_EMISSION_SOURCE.md) · [Modrinth Content Rules](https://modrinth.com/legal/rules/#4-copyright-and-reuploads)

## Upload file

Use one tested shader ZIP with `shaders/` at its root. The older Dynamic Lights resource pack has its own compatibility target and download. [Modrinth’s additional-file guidance](https://support.modrinth.com/en/articles/8793363-additional-files)
