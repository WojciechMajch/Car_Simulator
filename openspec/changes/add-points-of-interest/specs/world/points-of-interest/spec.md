## ADDED Requirements

### Requirement: Points of interest fill the map

The island SHALL have points of interest (diner, motel, quarry, mine entrance, radio relay, military checkpoint, oil field) on flat pads next to a road, at least 600 m from camps, junkyards and each other, without vegetation or rocks on the pad. Each SHALL have cover with collision.

#### Scenario: Driving to a POI
- **WHEN** the player follows a road past a POI
- **THEN** the POI pad lies beside the road, off the driving surface

### Requirement: Loot at points of interest, not in camps

Part pickups SHALL lie at points of interest, gas stations, ruins and the water tower, not in camps. The checkpoint and oil field SHALL roll a better loot table where rare parts are more common.

#### Scenario: Rich loot
- **WHEN** a pickup spawns at the checkpoint
- **THEN** it rolls the rich loot table
