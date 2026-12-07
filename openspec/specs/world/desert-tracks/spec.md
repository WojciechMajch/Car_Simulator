# world/desert-tracks Specification

## Purpose

Defines the gravel and dirt tracks that leave the highway corridor and cross the desert, how their lines are generated and graded, and how they are carved into the terrain so a vehicle can drive them.

## Requirements

### Requirement: Tracks leave the corridor on both sides

The generator SHALL create `tracks_per_side` (`2`) tracks on each side of the highway, the first of each side gravel and the rest dirt, each starting at the corridor edge and running outward into the desert.

#### Scenario: Looking for a route off the highway
- **WHEN** the car leaves an exit and reaches the corridor edge
- **THEN** a gravel track and a dirt track lead away from it in that half of the map

#### Scenario: Both halves
- **WHEN** the car explores either side of the highway
- **THEN** each side has its own tracks, and neither side's tracks cross the corridor to the other side

### Requirement: Tracks follow the terrain within a drivable gradient

Each track SHALL sample the terrain under its centreline, smooth that profile, and clamp it to `max_track_grade` (`14%`) between stations so no section is steeper than a vehicle can climb.

#### Scenario: Climbing out of a valley
- **WHEN** the car drives a track up a slope
- **THEN** the track climbs continuously without a step or a slope steeper than the export allows

#### Scenario: Crossing rough ground
- **WHEN** a track passes over noise-scale bumps
- **THEN** its surface is smoothed and the car does not bounce over each one

### Requirement: Tracks are carved into the terrain

Each track SHALL cut a flat bench of its width plus `1.5 m` into the height field, blend back into the desert over `track_blend` (`9 m`), and draw a surface ribbon `road_lift` (`4 cm`) above the bench, so the track neither floats nor clips through the ground.

#### Scenario: A track on a hillside
- **WHEN** the car drives a track cut into a slope
- **THEN** the surface sits on a bench with a graded shoulder above and below it, not on a floating ribbon

#### Scenario: Dirt surface
- **WHEN** the car drives a dirt track
- **THEN** the surface is narrower and darker than the gravel track and carries two worn ruts

### Requirement: Tracks are usable by the existing vehicle

Track surfaces SHALL be carried by the terrain's static collision, and SHALL NOT add per-segment colliders, moving platforms or modified vehicle code.

#### Scenario: Driving at speed
- **WHEN** the car drives a track at speed
- **THEN** the existing `RigidBody3D` vehicle is supported and steered by the same code as on the highway

#### Scenario: Rejoining the highway
- **WHEN** a track reaches the corridor
- **THEN** it meets the flat ground at `ground_level` so the car can drive back to the highway
