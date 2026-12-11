## Purpose

Defines the island's biome zones (desert, steppe, forest, coast), where they lie and how they blend, so each part of the map is recognisable.

## ADDED Requirements

### Requirement: The island has four recognisable zones

The basin floor SHALL be divided into desert, steppe, forest and coast zones, each with its own ground colours and plant species, blended over soft, noise-warped transitions of a few hundred metres. Zones SHALL only change colour and decoration, never terrain height or collision.

#### Scenario: Driving east from the spawn
- **WHEN** the car drives the highway from the western spawn toward the east
- **THEN** warm desert sand with cacti gives way to golden steppe grass with scattered round trees, and later to green forest with pines

#### Scenario: Southern shore
- **WHEN** the car reaches the south of the basin around the bay camps
- **THEN** the ground turns to pale sand with palms and dune grass

#### Scenario: Zone border
- **WHEN** the car crosses from one zone to the next
- **THEN** the colours blend gradually with no straight line or hard edge
