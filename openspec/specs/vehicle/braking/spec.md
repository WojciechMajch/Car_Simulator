# vehicle/braking Specification

## Purpose

Defines how the driver's brake input slows the car: the deceleration it produces, how that depends on the exported brake force and the car's mass, and the boundary rules that keep the car from being pushed backwards or decelerated past a standstill. Braking is a property of the car body, so it applies regardless of gear, clutch or engine state.

## Requirements

### Requirement: Brake input decelerates the car

The system SHALL decelerate the car while the brake input is held and the car is moving, in forward and reverse alike, with the applied force opposing the direction of travel.

#### Scenario: Braking while driving forward
- **WHEN** the car is moving forward and the brake input is held
- **THEN** a force opposing forward travel is applied and the car's forward speed decreases

#### Scenario: Braking while reversing
- **WHEN** the car is moving backwards and the brake input is held
- **THEN** a force opposing backward travel is applied and the car's backward speed decreases

#### Scenario: Brake released
- **WHEN** the brake input is not held
- **THEN** no brake force is applied and the car's speed changes only because of drive and resistance forces

#### Scenario: Braking independent of the drivetrain
- **WHEN** the brake input is held in neutral, with the clutch released, or with the engine stopped
- **THEN** the car still decelerates

### Requirement: Brake force scales with the exported value and the mass

The system SHALL produce a brake force equal to an exported brake force multiplied by the brake input strength, and the resulting deceleration SHALL be that force divided by the car's mass.

#### Scenario: Full brake input
- **WHEN** the brake input is at full strength and the exported brake force is `9000.0` N on a `1200` kg car
- **THEN** the brake deceleration is about `7.5` m/s² before resistance is counted

#### Scenario: Partial brake input
- **WHEN** the brake input strength is halved
- **THEN** the brake force is halved and the deceleration falls in proportion

#### Scenario: Mass changes
- **WHEN** the car's mass is changed
- **THEN** the brake deceleration changes in inverse proportion, without retuning the exported force

### Requirement: Braking never reverses the car

The system SHALL fade the brake force out as speed approaches zero and SHALL NOT apply more brake force than can remove the car's momentum within one physics step, so a held brake brings the car to a stop and holds it there.

#### Scenario: Holding the brake to a standstill
- **WHEN** the brake input is held until the car stops
- **THEN** the car comes to rest and does not begin moving in the opposite direction

#### Scenario: Brake held at a standstill
- **WHEN** the car is stationary and the brake input is held
- **THEN** no brake force is applied and the car does not oscillate around zero speed

### Requirement: Braking shares the single force function

The brake force SHALL be combined with the drivetrain and resistance forces and applied by the one function that pushes the car, so that exactly one force application call exists.

#### Scenario: One application point
- **WHEN** the car is given drive force and brake force in the same frame
- **THEN** both are summed inside the same function and pass through the same force application call

#### Scenario: Braking at the speed limit
- **WHEN** the brake is held while forward speed is at or above `max_speed`
- **THEN** the brake still decelerates the car
