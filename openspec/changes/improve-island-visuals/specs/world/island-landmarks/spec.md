## Purpose

Defines the landmarks and points of interest that let the player orient on the island.

## ADDED Requirements

### Requirement: Landmarks mark the zones

The island SHALL carry a rock arch, a water tower, a lighthouse, two mesas and three hoodoo clusters, each tall enough to be seen from far away, placed on the basin floor off every road and camp, and each with collision of its own.

#### Scenario: From the spawn
- **WHEN** the car stands at the spawn on the highway
- **THEN** the rock arch and a mesa are visible in the desert

#### Scenario: Roads stay clear
- **WHEN** a road passes near a landmark
- **THEN** the landmark and its collider stand beside the road, never on it

### Requirement: Points of interest

The island SHALL have an abandoned gas station beside the highway (canopy, pump islands, shop, price sign) and at least two oil pumpjacks with storage tanks beside gravel roads. The pumpjacks SHALL animate continuously. All of them SHALL have collision for their solid parts and stand off the road surface.

#### Scenario: Passing the gas station
- **WHEN** the car drives the highway past the gas station
- **THEN** it can pull onto the forecourt and use the pumps and shop as cover

#### Scenario: A pumpjack
- **WHEN** the player watches a pumpjack
- **THEN** its crank turns and its beam nods up and down with the arms following
