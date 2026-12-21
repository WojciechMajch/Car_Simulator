## ADDED Requirements

### Requirement: Engines are heavy items with their parts

An engine item SHALL store its type, specs and the condition of every part on it. It SHALL take a whole slot, never stack, and slow the player while carried.

#### Scenario: Carrying an engine
- **WHEN** an engine is in the player's inventory
- **THEN** walking and running are slower until no engine is carried
