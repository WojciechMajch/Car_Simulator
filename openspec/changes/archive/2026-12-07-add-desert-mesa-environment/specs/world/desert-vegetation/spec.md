# world/desert-vegetation Specification

## Purpose

Defines the sparse plant life and loose rock scattered over the generated desert, where it is allowed to appear, and how it is drawn.

## Requirements

### Requirement: Sparse vegetation is instanced, not placed by hand

The scene SHALL scatter dry bushes, small shrubs, dead trees, dry grass tufts and loose rocks over the desert using `MultiMeshInstance3D`, with an exported count, scale range and tint per type.

#### Scenario: Crossing the desert
- **WHEN** the car drives the desert
- **THEN** it passes scattered bushes, shrubs, dead trees, grass and rocks that were not placed in the scene by hand

#### Scenario: Density
- **WHEN** the car looks across the map
- **THEN** the ground is mostly bare, with vegetation in loose patches rather than a continuous cover

### Requirement: Placement respects the terrain

An instance SHALL only be placed where the terrain normal's slope is within its type's limit, its elevation is within its band, it is outside the highway corridor, and it is not on a track. The instance SHALL sit on the terrain height at its position.

#### Scenario: A cliff face
- **WHEN** a mesa cliff rises out of the desert
- **THEN** no bush or tree stands on the steep face; only the slopes the type allows carry plants

#### Scenario: A track
- **WHEN** a track crosses the desert
- **THEN** no vegetation or rock is placed on its surface or bench

### Requirement: Density varies by region

Vegetation density SHALL follow a fertility field, higher in the dry riverbeds and lower on open high ground, through an exported density read from the terrain.

#### Scenario: A dry wash
- **WHEN** the car reaches a riverbed
- **THEN** the wash carries more scrub and grass than the open plain around it

#### Scenario: A mesa top
- **WHEN** the car reaches a mesa top
- **THEN** the top is sparser than the wash below

### Requirement: Instances are varied and efficient

Each instance SHALL get a random yaw, a scale from its export range and a tinted instance colour, SHALL use one low-poly mesh per type, and dry grass SHALL NOT cast shadows.

#### Scenario: A line of bushes
- **WHEN** several bushes stand near each other
- **THEN** they differ in size, orientation and colour rather than repeating identically

#### Scenario: Cost of the scatter
- **WHEN** the scene starts
- **THEN** each vegetation type is one instanced draw and the grass adds no shadow pass
