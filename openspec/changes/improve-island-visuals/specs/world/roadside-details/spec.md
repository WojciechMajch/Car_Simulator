## Purpose

Defines the small details along the island's roads (surface decals and roadside markers) that make the roads look used and readable.

## ADDED Requirements

### Requirement: Roads carry dust and tyre marks

Roads SHALL show tyre marks and dust patches as decals placed deterministically along them, which do not affect physics and fade out with distance.

#### Scenario: Driving the highway
- **WHEN** the car drives the highway
- **THEN** occasional tyre marks and dust patches are visible and the car drives over them without any bump

### Requirement: Road edges are marked

Roads SHALL be lined with small reflector posts beside, never on, the driving surface, culled by distance and without collision.

#### Scenario: Shoulder
- **WHEN** the car drives along a road
- **THEN** reflector posts mark both edges at intervals and disappear with distance

### Requirement: Guardrails only where needed

The highway SHALL carry guardrails only beside a drop of more than about 4 m, on the outside of tight bends and on the approach to the tunnel. Each run SHALL have gaps at intervals and sloped ends. Removed rails SHALL have no collision, so cars can leave the road for the terrain almost everywhere.

#### Scenario: Leaving the highway
- **WHEN** the car steers off a straight, flat stretch of highway
- **THEN** it drives onto the terrain without meeting a wall

#### Scenario: Approaching the tunnel
- **WHEN** the car nears the tunnel
- **THEN** guardrails line the road in runs with gaps and sloped ends

### Requirement: Gravel shoulders

Paved and gravel roads SHALL have a strip of loose gravel along both edges that blends into the ground and sits below the road surface.

#### Scenario: Road edge
- **WHEN** the player looks at the edge of the highway or a gravel road
- **THEN** a gravel strip lies between the road and the terrain
