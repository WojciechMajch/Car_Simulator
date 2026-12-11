## Purpose

Defines the landmarks that let the player orient on the island.

## ADDED Requirements

### Requirement: Landmarks mark the zones

The island SHALL carry at least a rock arch in the desert, a water tower in the steppe and a lighthouse on the southern coast, each tall enough to be seen from far away, placed off every road and camp, and each with simple collision of its own.

#### Scenario: From the spawn
- **WHEN** the car stands at the spawn on the highway
- **THEN** the rock arch is visible in the desert nearby

#### Scenario: Finding the coast
- **WHEN** the player looks south from the middle of the basin
- **THEN** the lighthouse is visible and leads toward the coast

#### Scenario: Roads stay clear
- **WHEN** a road passes near a landmark
- **THEN** the landmark and its collider stand beside the road, never on it
