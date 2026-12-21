## ADDED Requirements

### Requirement: Used engines are bought and sold at junkyards

Junkyards SHALL sell used engines with random part conditions, priced by type and condition, the V8 highest. Selling an engine SHALL pay by its condition and always less than buying it costs.

#### Scenario: Full inventory
- **WHEN** the player buys an engine with no free slot
- **THEN** the engine lies as a pickup in the red zone

#### Scenario: Buy and sell back
- **WHEN** the player buys an engine and sells it straight back
- **THEN** the player has less money than before
