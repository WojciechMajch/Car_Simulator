# vehicle/ownership Specification

## Purpose
Added by the junkyard trading change (2026-12-16).

## Requirements

### Requirement: Vehicles record an owner

Every vehicle SHALL have an owner id: nobody (`0`), the junkyard (`-1`) or a player's peer id. Vehicles placed in the scene without an owner belong to nobody and behave exactly as before. The starting car SHALL belong to the local player.

#### Scenario: Unowned parked car
- **WHEN** the player walks to a parked car in the world
- **THEN** it can be entered and driven as before, but cannot be sold

### Requirement: Cars for sale cannot be driven

A seat whose vehicle belongs to the junkyard SHALL not be offered for entry.

#### Scenario: Walking to a display car
- **WHEN** the player stands at a car for sale
- **THEN** the prompt offers to buy it, not to enter it
