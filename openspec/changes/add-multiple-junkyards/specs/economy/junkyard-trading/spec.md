## REMOVED Requirements

### Requirement: The junkyard stands beside the highway
**Reason**: Replaced by several yards away from the spawn.
**Migration**: See "Junkyards stand at roads across the island".

## ADDED Requirements

### Requirement: Junkyards stand at roads across the island

Three junkyards SHALL be placed on flattened layout sites in different regions, each at least 900 m from the spawn and 1200 m from the others, with its gate facing a road at most 90 m away, a level gate (step under 0.3 m) and a clear driveway. No scatter, rocks, wrecks or props SHALL lie inside the walls.

#### Scenario: Driving to a yard
- **WHEN** the player follows the road to any yard
- **THEN** they can drive straight through the gate onto the level yard floor

### Requirement: Each junkyard trades on its own

Every junkyard SHALL have its own display bays, transaction zone, counter and restock timers. Buying or selling at one yard SHALL NOT change another yard's bays, zone or timers, and a yard SHALL only sell cars from its own bays. Wallet, vehicle ownership and the catalog are shared.

#### Scenario: Two yards
- **WHEN** a car is bought at one yard while another yard's zone is empty
- **THEN** the other yard still has all its cars and can sell one at once

### Requirement: Junkyards are visible from afar

Each junkyard SHALL have a landmark sign at least 20 m above its floor showing "JUNKYARD" and the yard's name.

#### Scenario: Spotting a yard
- **WHEN** the player looks towards a yard from a few hundred metres
- **THEN** the sign stands out above the horizon
