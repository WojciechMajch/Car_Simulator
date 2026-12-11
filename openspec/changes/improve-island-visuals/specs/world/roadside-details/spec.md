## Purpose

Defines the details along the island's roads and in the open desert (decals, markers, guardrails, power line, props and cover) that make the map look used, readable and playable.

## ADDED Requirements

### Requirement: Roads carry dust, tyre marks and sand drifts

Roads SHALL show tyre marks, dust patches and tongues of sand blown over their edges as decals placed deterministically along them, which do not affect physics and fade out with distance.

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

### Requirement: A power line follows the highway

Wooden power poles SHALL line one side of the highway at regular intervals, some slightly leaning, carrying three sagging wires between them. Poles SHALL have collision; wires SHALL NOT.

#### Scenario: Driving the highway
- **WHEN** the car drives the highway
- **THEN** a line of poles with sagging wires runs beside it, off the road

### Requirement: Cover for gunfights

Rusted car wrecks (upright, on their side or on their roof), cover rocks and oil drums SHALL be placed beside roads, around camps and in the open desert, each with collision, so players find cover in most places. They SHALL stand off every road surface and leave room to drive between them.

#### Scenario: Taking cover
- **WHEN** a player crouches behind a wreck, rock or drum
- **THEN** it blocks shots and the car cannot drive through it

### Requirement: Small desert props

Animal skulls and bones and runs of old wooden fence with gaps SHALL be scattered in the desert and along dirt and gravel roads, without collision, so they never block driving.

#### Scenario: Driving through a fence
- **WHEN** the car drives through an old fence
- **THEN** it passes without being stopped
