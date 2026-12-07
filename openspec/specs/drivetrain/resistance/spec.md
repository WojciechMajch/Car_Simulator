# drivetrain/resistance Specification

## Purpose

Defines the forces that oppose the car's motion - rolling resistance and air drag - how they depend on the exported values and the body's mass, and their place in the single function that pushes the car.

## Requirements

### Requirement: Rolling resistance opposes motion

The system SHALL apply a rolling resistance force proportional to the car's mass and to an exported coefficient, opposing the direction of travel, so that a car with no drive force slows down.

#### Scenario: Coasting
- **WHEN** no drive force is applied and the car is rolling
- **THEN** speed decreases while the exported coefficient is above zero

#### Scenario: Stationary car
- **WHEN** the car's speed is at or near zero
- **THEN** rolling resistance does not push the car in either direction and does not make it oscillate around a standstill

#### Scenario: Mass changes
- **WHEN** the car's mass is changed
- **THEN** rolling resistance changes in proportion, without retuning the coefficient

### Requirement: Air drag grows with the square of speed

The system SHALL apply an air drag force of `0.5 * air_density * drag_coefficient * frontal_area * speed²` opposing the direction of travel, with the coefficient and the frontal area as exported values.

#### Scenario: Higher speed, stronger drag
- **WHEN** speed doubles
- **THEN** air drag roughly quadruples

#### Scenario: Top speed becomes stable
- **WHEN** drive force in the selected gear equals the sum of rolling resistance and air drag
- **THEN** speed stops changing instead of continuing to rise

#### Scenario: Drag is small at low speed
- **WHEN** the car moves slowly
- **THEN** air drag is negligible compared with rolling resistance and the drive force available

### Requirement: Resistance shares the single force function

Drivetrain force and both resistance forces SHALL be combined and applied by the one function that pushes the car, so that exactly one force application call exists and a later `VehicleBody3D` migration replaces a single place.

#### Scenario: One application point
- **WHEN** the car is given drivetrain force, rolling resistance or air drag
- **THEN** all three pass through the same function and the same force application call

#### Scenario: Above maximum speed
- **WHEN** forward speed is at or above `max_speed`
- **THEN** drive force is suppressed while resistance forces still apply, so the car slows rather than being frozen at its speed

#### Scenario: Resistance never reverses the car
- **WHEN** resistance would decelerate the car past a standstill within one physics step
- **THEN** the applied force is limited so that resistance only reduces speed toward zero
