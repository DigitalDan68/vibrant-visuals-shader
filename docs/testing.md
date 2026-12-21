# Testing DigitalDan's Vibrant Visuals Shader

Use Minecraft Java 26.4.1 with Vulkan, Iris 1.12.5, and Sodium 0.9.4 to reproduce the v2.0.0 test setup. Start with the default shader settings, then change one setting at a time. Record the GPU, graphics backend, mod and resource-pack versions, coordinates, and time of day.

## Lighting and materials

- Build a fence and place an opaque block and stained glass over a flat floor. Freeze the sun and walk and turn around the scene. Then hold the camera still while the sun moves. Compare the default 20-tick interval with real-time shadows and optional temporal stabilization.
- Use a repeater to feed 15 redstone dust segments alongside an unpowered segment. Compare noon and night with bloom enabled and disabled.
- Check torches, lanterns, fire, glow lichen, copper bulbs, glowing ores, and Nether stem veins. Inspect lit and unlit variants and make sure fire does not cast flame-shaped shadows.
- Inspect iron and copper highlights from several angles, including weathered and waxed copper, and repeat with labPBR normal and specular maps.
- Compare a blaze with enchanted armor on a stand. Include armor with and without a trim and compare the halo around each against a dark background.

## Atmosphere and water

- View clouds from below, between layers, and above them. Compare different upper cloud counts and check their appearance from underwater.
- Check shallow and deep pools, glass walls, flowing water, and multiple biome water colors. Inspect reflections, submerged surfaces, and shoreline transitions while walking and diving.
- Check fog at dawn, noon, and dusk along a long sightline. Compare Warped Forest fog with other Nether biomes and inspect a cave for light leaks.
- Compare the End sky before and after the dragon fight. Test The Sift, Particle Rain, or LambDynamicLights with their respective integrations enabled when installed.

## Rendering with optional mods

- With Distant Horizons, inspect transitions between near and distant terrain, glass, leaves, and water from a fixed camera position.
- With LambDynamicLights, swap held lights and enchanted items between hands, drop them, and clear both hands. Look for stale illumination or flicker.
- For performance comparisons, keep the view, render distance, resolution, and settings fixed. Let the scene settle before recording frame times.
