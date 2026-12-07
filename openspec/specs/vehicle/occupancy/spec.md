# vehicle/occupancy Specification

## Purpose

Defines what the vehicle does while nobody is sitting in it: which inputs reach it, how it stays parked, and why the engine is not part of any of that.

## Requirements

### Requirement: Driving input only reaches an occupied vehicle

The vehicle SHALL ignore throttle, reverse, steering, clutch, brake, ignition, acceleration-mode and shift input while its seat is unoccupied, and SHALL accept all of them again when the seat is taken.

#### Scenario: Keys pressed outside the car
- **WHEN** the player stands outside the car and presses W, A, S, D, Space, E, Q, I or Ctrl
- **THEN** the car does not move, shift, change mode or start

#### Scenario: Back in the seat
- **WHEN** the player enters the car
- **THEN** every one of those keys works exactly as before this change

### Requirement: An unoccupied car holds its ground

While unoccupied the vehicle SHALL apply its brake and hold the clutch in, so a car left in gear with the engine idling cannot creep away, and SHALL keep simulating its drivetrain, audio and dashboard.

#### Scenario: Left idling in gear
- **WHEN** the player exits with the engine running and the car in 1st
- **THEN** the car stays where it is and the engine keeps idling

#### Scenario: On a slope
- **WHEN** the player exits on sloping ground
- **THEN** the car is held by the brake instead of rolling away

### Requirement: The engine state is independent of occupancy

Entering and leaving SHALL NOT start, stop or stall the engine, and no occupancy change SHALL touch the drivetrain.

#### Scenario: Exiting with the engine running
- **WHEN** the player leaves the car with the engine running
- **THEN** it keeps running and idling while the player walks away, and the shut-down sound does not play

#### Scenario: Exiting with the engine off
- **WHEN** the player leaves the car with the engine off
- **THEN** it stays off, and the ignition still starts it after re-entering

#### Scenario: Shutting down
- **WHEN** the player wants the engine off
- **THEN** the ignition key inside the car is still the only way to stop it
