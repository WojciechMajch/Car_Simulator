## ADDED Requirements

### Requirement: Controls panel

The HUD SHALL list the most important actions possible right now with their keys. Keys SHALL be read from the InputMap, and an action the panel does not know SHALL still be listed.

#### Scenario: Engine off
- **WHEN** the player sits in a car with the engine off
- **THEN** "Start engine" is listed and lights up briefly, and the throttle is not listed

#### Scenario: Rebound key
- **WHEN** an action is bound to another key
- **THEN** the panel shows the new key

#### Scenario: Folding
- **WHEN** the player presses the `toggle_controls` key
- **THEN** the panel folds or unfolds and remembers it for the next start

#### Scenario: First ride
- **WHEN** the player enters a car for the first time
- **THEN** the panel is unfolded, and folds when they get out

### Requirement: Interaction prompts

Prompts SHALL show the key as a keycap below the crosshair, and a ring around it SHALL fill while the key is held.

#### Scenario: Removing a part
- **WHEN** the player holds the key on a fitted part
- **THEN** the ring fills until the part comes off

### Requirement: Messages

Messages SHALL appear as toasts that stack and fade out, distinguishable as info, warning or error by colour and sign.

#### Scenario: Two messages in a row
- **WHEN** a second message arrives while the first is up
- **THEN** both are visible
