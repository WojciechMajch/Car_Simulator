## ADDED Requirements

### Requirement: Wrecks can be searched

Every abandoned wreck SHALL offer a hold-F search with a progress bar. A search SHALL give metal scrap and, by a weighted loot table resource, a chance at engine parts in a random condition, which they keep in the inventory. A searched wreck SHALL show "Already searched" until a configurable respawn time has passed.

#### Scenario: Searching twice
- **WHEN** the player searches a wreck and then searches it again
- **THEN** the first search gives loot and the second gives nothing and says "Already searched"

#### Scenario: Full inventory
- **WHEN** the player searches with no room for all finds
- **THEN** nothing is taken, "Inventory full" is shown and the wreck stays unsearched

### Requirement: Parts lie at points of interest

Engine parts SHALL lie as pickups around camps, gas stations, ruins and the water tower, at seeded spots off roads and outside junkyards, and SHALL return to the same spot a configurable time after being taken. Rare parts (pistons, injectors) SHALL be rarer than common ones (spark plugs, filters).

#### Scenario: Taking a part
- **WHEN** the player picks up a part and the respawn time passes with no player near
- **THEN** the part is in the inventory with its condition and a new part lies on the same spot

### Requirement: One loot authority

All loot state (searched wrecks, pickup spots) SHALL live in one service that takes the acting peer id, so a server can own it.

#### Scenario: Seeded loot
- **WHEN** the same wreck is searched with the same seed
- **THEN** it gives the same finds
