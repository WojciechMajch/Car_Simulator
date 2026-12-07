# world/desert-terrain Specification

## Purpose

Defines the generated desert around the highway: the height field, the mesas and valleys, the dry washes, the corridor that keeps the road flat, the vertex-coloured materials, and the chunked collision the car drives on.

## Requirements

### Requirement: The desert is built around the highway corridor

The terrain SHALL be exactly `ground_level` (`2.0`) inside `corridor_width` (`250 m`), SHALL blend to its natural height over `corridor_blend` (`90 m`) outside that width, and SHALL omit its own surface where the highway's flat strip already covers it.

#### Scenario: Driving the highway
- **WHEN** the car drives the highway, an exit or an avenue
- **THEN** the ground under it is flat at the same height as before this change, and the car does not meet a step at the corridor edge

#### Scenario: Leaving the corridor
- **WHEN** the car leaves the flat corridor into the desert
- **THEN** the ground rises or falls gradually over the blend distance instead of starting at a cliff

### Requirement: The terrain has large natural elevation change

The terrain SHALL include flat-topped mesas with steep rocky sides, depressions, rolling plains and dry riverbeds, with exported mesa count, radius range, height range, plateau fraction and rim roughness.

#### Scenario: Looking across the map
- **WHEN** the car drives the desert or looks off the highway
- **THEN** mesas stand `22 m` to `68 m` above the corridor with flat tops and visible cliffs, and the ground between them rolls rather than staying flat

#### Scenario: A mesa top
- **WHEN** the car climbs a mesa by a track
- **THEN** the top is a broad flat surface that can later hold a settlement or outpost

#### Scenario: A dry wash
- **WHEN** the car crosses a riverbed
- **THEN** the ground dips into a wide wash with pale sediment and climbs out the far side

### Requirement: Generation is seeded and configurable

Every height SHALL be a pure function of `(x, z)` and `terrain_seed`, and world size, resolution, maximum elevation, mesa frequency and size, valley depth, noise scale and material colours SHALL be exported.

#### Scenario: Rebuilding the world
- **WHEN** the seed, resolution, mesa or colour exports are changed and the scene is reloaded
- **THEN** the desert is rebuilt to match, without editing meshes or the scene by hand

#### Scenario: Same seed twice
- **WHEN** the scene is loaded twice with the same seed
- **THEN** the terrain, tracks and scatter are placed identically

### Requirement: Materials transition gradually

The terrain SHALL use vertex colours sampled from an exported palette containing sand, hard-packed dirt, gravel, exposed rock, sandstone, mesa top and riverbed sediment, blended by noise, height and slope, and SHALL NOT divide the map into hard colour regions.

#### Scenario: Looking at a slope
- **WHEN** the flat sand meets a rocky slope
- **THEN** the colour passes through dirt and gravel into rock, with no straight seam between two colours

#### Scenario: Colour balance
- **WHEN** the desert is lit by the scene's sun
- **THEN** the sandstone reads as dusty warm rock, not as a saturated orange

### Requirement: The terrain carries vehicle collision

The height field SHALL be meshed in square chunks, each with its own triangle collider, SHALL use smooth normals from the shared height grid, and SHALL cover the whole map inside the boundary walls.

#### Scenario: Driving off the corridor
- **WHEN** the car drives any point of the desert inside the walls
- **THEN** it is supported by static terrain collision continuous with the flat corridor

#### Scenario: Chunk seams
- **WHEN** the car crosses the boundary between two terrain chunks
- **THEN** the surface and the shading are continuous, with no crack or visible ridge
