# world/desert-atmosphere Specification

## Purpose

Defines the light, sky, fog and colour grade of the desert, so the map reads as a harsh late afternoon rather than a flat lit plane.

## Requirements

### Requirement: A low, warm sun lights the desert

The scene SHALL use its `DirectionalLight3D` as a warm sun, placed from an exported elevation and azimuth, with shadows enabled and a shadow distance that covers the near desert.

#### Scenario: Driving in daylight
- **WHEN** the car drives the desert
- **THEN** mesas and plants throw long shadows across the ground and the light is warm rather than white

#### Scenario: Under the sun
- **WHEN** the camera looks toward the sun
- **THEN** the terrain is lit from a low angle consistent with the sky's sun position

### Requirement: The sky and distance are hazy

The `WorldEnvironment` SHALL carry a procedural sky, ambient light from that sky, aerial-perspective fog and a height fog layer, so distant mesas fade and the far end of the `4 km` map is not a hard edge.

#### Scenario: Looking down the highway
- **WHEN** the car looks along the highway
- **THEN** the far end fades into pale haze instead of ending at the wall

#### Scenario: Looking into a valley
- **WHEN** the car looks across a low wash
- **THEN** a thin layer of haze sits in the low ground

### Requirement: The palette stays dusty

The atmosphere SHALL use ACES tonemapping and a saturation export below `1.0`, with muted warm sky, fog and sun colours, so sandstone does not read as saturated orange.

#### Scenario: Sandstone cliffs
- **WHEN** the car looks at a lit mesa face
- **THEN** the rock reads as dusty tan and terracotta, not neon orange

### Requirement: Atmosphere is one component and not a weather system

Sun, sky and fog SHALL be produced by one `WorldEnvironment` component from exports. The scene SHALL NOT gain a day/night cycle, weather states, rain, wind or time progression.

#### Scenario: Changing the light
- **WHEN** the sun elevation, azimuth, colour, fog or saturation exports are changed and the scene reloads
- **THEN** the atmosphere is rebuilt to match, without editing the scene by hand

#### Scenario: No weather
- **WHEN** the scene runs
- **THEN** the sky, fog and light stay fixed, with no weather system or clock running
