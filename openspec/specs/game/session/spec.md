# game/session Specification

## Purpose

Defines how the running game ends from inside its own window.

## Requirements

### Requirement: Escape ends the session

Pressing Escape SHALL quit the game, and SHALL do so whether the player is on foot or sitting in a vehicle, because the handler never looks at what is being controlled.

#### Scenario: Quitting from either state
- **WHEN** the player presses Escape while walking, or while driving
- **THEN** the window closes and the process exits

#### Scenario: Any other key
- **WHEN** the player presses any other bound key
- **THEN** the game keeps running
