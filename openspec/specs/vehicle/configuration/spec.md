# vehicle/configuration Specification

## Purpose

Defines where a vehicle's chassis numbers live, how the existing controller applies them, what a car does without a configuration, why engine and gearbox settings are not part of it, and the observable difference two configurations must produce. Vehicle-specific handling is data; there is still one controller.

## Requirements

### Requirement: Chassis configuration is one resource per vehicle

The system SHALL read a vehicle's mass, steering authority, brake force, rolling resistance, drag coefficient, frontal area and rolling epsilon from a `VehicleStats` resource assigned to the vehicle controller, and SHALL NOT require a controller script, scene or physics body of its own per vehicle.

#### Scenario: Two vehicles, one controller
- **WHEN** two vehicles each have a different `VehicleStats` assigned
- **THEN** each drives with its own values and both use the same `carscript.gd`

#### Scenario: A heavier vehicle
- **WHEN** the assigned resource has `mass = 2600.0`
- **THEN** the body's mass is 2600 kg once the car has entered the tree

#### Scenario: Handling values are changed in the resource
- **WHEN** `brake_force`, `max_steering_yaw_rate`, `rolling_resistance_coefficient`, `drag_coefficient` or `frontal_area` is edited in the resource
- **THEN** the car uses the new value without any script change, the next time it enters the tree

### Requirement: The configuration is applied when the car enters the tree

The system SHALL copy the configured values onto the body in `_ready()`, and SHALL expose `apply_stats()` so a resource swapped at runtime can be re-read.

#### Scenario: Entering the scene
- **WHEN** the car is added to the scene tree with a resource assigned
- **THEN** mass, steering, brake and resistance values are those of the resource before the first physics frame

#### Scenario: Swapping the resource at runtime
- **WHEN** `stats` is replaced and `apply_stats()` is called
- **THEN** the body drives with the new values

### Requirement: A car without a configuration still loads and drives

The system SHALL fall back to the controller's built-in chassis defaults when no resource is assigned, and SHALL report the missing assignment once with a warning rather than failing to load or erroring every frame.

#### Scenario: Fire the car with no resource
- **WHEN** a vehicle controller has `stats` empty
- **THEN** the car loads, drives with the controller's default chassis values, and one warning is logged

#### Scenario: The old scene keeps working
- **WHEN** `main.tscn` is loaded with the resource it now carries
- **THEN** the car's handling matches the tune it had before the resource existed

### Requirement: Engine and gearbox settings are not part of the chassis

The chassis resource SHALL NOT hold engine or gearbox values. Idle speed, redline, torque behaviour, gear ratios, final drive and shifting rules SHALL live in the vehicle's `EngineSpecs` (see `drivetrain/engine-configuration`), not in `VehicleStats`.

#### Scenario: Replacing a chassis resource
- **WHEN** a vehicle's `VehicleStats` is replaced
- **THEN** engine speed behaviour, torque, gear ratios, final drive and shift rules are unchanged

#### Scenario: The same drivetrain under another body
- **WHEN** the `drivetrain.tscn` instance is used by another vehicle
- **THEN** it behaves exactly as it does in the current car, and nothing about the chassis has to be copied into it

### Requirement: Two configurations produce different behaviour

Two vehicles whose only difference is their `VehicleStats` SHALL accelerate, brake and steer differently, in the direction the configured values imply.

#### Scenario: Lighter car accelerates harder
- **WHEN** a 1200 kg car and a 2600 kg car share one drivetrain force and both pull away in 1st
- **THEN** the 1200 kg car is noticeably faster: measured about 18.5 km/h at 2 s against about 7.2 km/h

#### Scenario: Heavier car brakes over a longer distance
- **WHEN** both are stopped from 90 km/h in neutral with their own brake force
- **THEN** the 2600 kg car travels further: measured about 47.3 m against about 40.3 m

#### Scenario: Steering authority follows the configuration
- **WHEN** both hold full right lock at 54 km/h
- **THEN** each reaches about its configured yaw rate and the softer chassis turns less: measured about 1.18 rad/s against about 0.69 rad/s

### Requirement: Suspension values are carried but not applied yet

The chassis resource SHALL export suspension spring stiffness, damping, rest length and maximum travel, and these values SHALL NOT change the car's motion until wheel suspension exists.

#### Scenario: Editing suspension values
- **WHEN** any suspension value in the resource is changed
- **THEN** the car drives exactly as before, because the body has no suspension yet
