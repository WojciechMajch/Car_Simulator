## ADDED Requirements

### Requirement: Engines steam only when overheating

The engine SHALL show white steam only from 85 % of the critical temperature, denser up to the critical temperature, and fading slowly as it cools. Worn or missing parts SHALL NOT smoke otherwise.

#### Scenario: Cold engine with bad parts
- **WHEN** an engine with worn pistons and filters runs at normal temperature
- **THEN** it shows no smoke

### Requirement: Battery slot uses the model's battery

On vehicles with an engine model the battery slot SHALL use the model's battery mesh for highlight, hiding when removed and the ghost; a generated box SHALL only be a fallback.

#### Scenario: Removing the battery
- **WHEN** the battery is removed
- **THEN** the model's battery mesh hides and shows as a ghost with the hood open

### Requirement: Parts wear while the engine runs

Fitted parts SHALL lose condition only while the engine runs, faster at high revs and when overheated, with per-part rates in `aging.tres` so that no part goes from 100 % to 0 % in under 3 hours at full revs without overheating. Wear SHALL be booked every few seconds.

#### Scenario: Idle versus full revs
- **WHEN** two engines run ten minutes, one at idle and one at full revs
- **THEN** the idling engine's parts lose only a small fraction of the other's wear
