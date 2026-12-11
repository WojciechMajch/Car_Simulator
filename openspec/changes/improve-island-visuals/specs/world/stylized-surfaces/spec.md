## Purpose

Defines how the island's terrain, road and prop surfaces are shaded in the stylized look, without changing their collision.

## ADDED Requirements

### Requirement: Terrain is colour zones with soft variation

The terrain SHALL show its zone and rock colours with soft, low-contrast noise variation, not photographic texture.

#### Scenario: Open ground
- **WHEN** the camera looks across flat ground
- **THEN** it shows large soft colour patches and fine variation, not a single flat colour and not a repeating texture

### Requirement: Roads are varied and readable

Road surfaces SHALL vary slightly in colour along their length and show dusty, lighter edges blending into the ground; asphalt SHALL stay clearly darker than gravel and dirt.

#### Scenario: Driving a gravel road
- **WHEN** the car drives a gravel road
- **THEN** the surface varies in tone and the edges fade softly into the terrain

### Requirement: Props use subtle toon shading

Man-made props and rocks SHALL use a subtle toon/cel diffuse response, so light and shadow sides separate into soft bands.

#### Scenario: A guardrail in the sun
- **WHEN** the car passes the highway furniture
- **THEN** lit and shadowed faces read as distinct soft bands

### Requirement: Shading changes do not touch collision

Shading changes SHALL NOT add, remove or alter any collision shape of the terrain, roads or props.

#### Scenario: Driving after the change
- **WHEN** the car drives the same route as before the change
- **THEN** it behaves the same: same grip, same bumps, same spawn
