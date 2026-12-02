# world/highway-furniture Specification

## Purpose

Defines what stands on the highway besides the road surface: the barrier that separates the carriageways, the lighting down the median, and the signs that announce each exit.

## Requirements

### Requirement: The carriageways are separated by a barrier

A concrete barrier SHALL run the full length of the highway in the median at `x = 0`, `0.9 m` tall and `0.6 m` wide at its base, and SHALL be solid to the car.

#### Scenario: Crossing the median
- **WHEN** the car drives into the median from either carriageway
- **THEN** the barrier stops it instead of letting it cross to the other carriageway

#### Scenario: Along the highway
- **WHEN** the car drives the length of the highway
- **THEN** the barrier runs continuously beside it with no gaps

### Requirement: The highway is lit from the median

Lamp posts SHALL stand in the median every `light_spacing` (`70 m`), each with a pole, an arm over each carriageway and an emissive lamp head at the arm ends, and SHALL NOT add shadow-casting lights or per-lamp light nodes.

#### Scenario: Driving under the lights
- **WHEN** the car drives along the highway
- **THEN** lamp posts pass overhead at a regular spacing on the median

#### Scenario: Cost of the lighting
- **WHEN** the scene starts
- **THEN** the lamp posts are drawn as instanced geometry with emissive heads, and no light nodes are created for them

### Requirement: Each exit is announced by a sign

Each exit SHALL have a gantry over its carriageway `sign_lead_distance` (`60 m`) before the deceleration lane starts, carrying a green panel that shows the exit number and the type of district it leads to.

#### Scenario: Approaching an exit
- **WHEN** the car approaches an exit on its side of the highway
- **THEN** a sign over its carriageway reads `EXIT n` and `URBAN` or `SUBURBAN` before the deceleration lane begins

#### Scenario: Sign faces its traffic
- **WHEN** the car drives either carriageway
- **THEN** the signs for that carriageway's exits face it, and the other carriageway's signs face away

### Requirement: Furniture is part of the generated world

The barrier, the lighting and the signs SHALL be produced by the same procedural highway node that builds the road, from its exports, and SHALL NOT require hand-placed nodes in the scene.

#### Scenario: Rebuilding the world
- **WHEN** the highway node's spacing, size or colour exports are changed and the scene is reloaded
- **THEN** the furniture is rebuilt to match, without editing the scene by hand

#### Scenario: Headless load
- **WHEN** the project loads headless with no display
- **THEN** the furniture is built without errors and the car's drivable surface and collision are unchanged
