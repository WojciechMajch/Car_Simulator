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

### Requirement: Roads sit in a carved bed and never under the terrain

Every road SHALL be cut into the terrain as a flat bed wider than the road, blended back into the ground by an embankment of at least about 6 m that widens with the height difference, and limited to its maximum grade in both directions. Where roads cross, the lesser road SHALL meet the better road's height. The drawn road surface SHALL lie a few centimetres above the terrain everywhere, and the terrain mesh and its collision SHALL come from the same height grid.

#### Scenario: Looking along a road
- **WHEN** the camera looks along any road, from close or from far
- **THEN** no terrain shows through the road surface

#### Scenario: A junction
- **WHEN** a dirt or gravel road meets the highway
- **THEN** both meet at the same height and the highway surface is intact

#### Scenario: Parked cars
- **WHEN** the scene loads
- **THEN** every car and the player start on top of the ground, not inside it

### Requirement: Shading changes do not touch collision

Shading changes SHALL NOT add, remove or alter any collision shape. The terrain collision changes only through the height field (road beds, dunes, dry lakes), from which mesh and collision are built together; vehicle collision and driving physics stay unchanged.

#### Scenario: Driving after the change
- **WHEN** the car drives the same route as before the change
- **THEN** it behaves the same: same grip, same bumps, same spawn

### Requirement: Cloud shadows

Soft cloud shadows SHALL drift over the terrain, roads, grass and foliage together, darkening and slightly cooling what lies beneath.

#### Scenario: Drifting shadow
- **WHEN** the player watches the landscape for a while
- **THEN** large soft shadows move slowly across ground and vegetation
