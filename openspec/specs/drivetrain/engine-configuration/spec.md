# drivetrain/engine-configuration Specification

## Purpose

Defines where a vehicle's engine and gearbox settings live, how the drivetrain applies them, and what a level with more than one vehicle requires of the shared controller.

## Requirements

### Requirement: Engine and gearbox configuration is one resource per vehicle

The system SHALL read a vehicle's engine force, engine speed limits, rev response rates, limiter and braking torque, stall rules, gear ratios, final drive and shift rules from an `EngineSpecs` resource, and SHALL NOT require a different `CarEngine`, `Transmission` or `drivetrain.tscn` per engine.

#### Scenario: A different engine
- **WHEN** a vehicle is assigned an `EngineSpecs` with a different `max_engine_force` and gear ratios
- **THEN** that vehicle pulls and shifts with those values while the other vehicle keeps its own

#### Scenario: One drivetrain scene
- **WHEN** two vehicles each carry their own instance of `drivetrain.tscn`
- **THEN** each instance behaves according to the resource its vehicle assigns, and the scene file itself is unedited

#### Scenario: Values are changed in the resource
- **WHEN** `redline_rpm`, `gear_ratios`, `final_drive` or a shift threshold is edited in the resource
- **THEN** the next time the car enters the tree it drives and shifts with the new value without a script change

### Requirement: The engine configuration is applied when the car enters the tree

The system SHALL copy the engine and gearbox values onto the drivetrain's nodes in `_ready()`, before the first physics frame, and SHALL expose the application point so a resource swapped at runtime can be re-read.

#### Scenario: Entering the scene
- **WHEN** a car with an `EngineSpecs` assigned is added to the scene tree
- **THEN** the engine's idle, redline and stall rules and the gearbox's ratios and shift rules are those of the resource before the first physics frame

#### Scenario: The gearbox after applying ratios
- **WHEN** a gearbox's ratios are replaced
- **THEN** its gear map is rebuilt from the new ratios and it sits in neutral

#### Scenario: A car without an engine resource
- **WHEN** a vehicle has no `EngineSpecs` assigned
- **THEN** the drivetrain keeps the values its own nodes carry and the car still drives

### Requirement: The engine resource holds no chassis values

The engine resource SHALL NOT hold mass, steering, braking or resistance values, and the chassis resource SHALL NOT hold engine or gearbox values, so an engine can be moved between vehicles and a body can be changed without touching the other.

#### Scenario: Moving an engine
- **WHEN** an `EngineSpecs` used by one vehicle is assigned to another
- **THEN** the receiving vehicle's mass, steering, brake force and resistance are unchanged

### Requirement: More than one vehicle can share a level

The system SHALL support several vehicles in one scene, each with its own configuration, seat and chase camera, and only the vehicle the player is sitting in SHALL respond to driving input and write the shared dashboard.

#### Scenario: A parked second car
- **WHEN** the player is on foot with two configured cars in the level
- **THEN** neither car responds to the driving keys and neither writes the dashboard

#### Scenario: Entering the second car
- **WHEN** the player enters the second car
- **THEN** that car answers the keys with its own chassis and engine values, its own camera becomes current, and the dashboard shows its telemetry

#### Scenario: A model without wheels
- **WHEN** a vehicle's model has no wheel nodes to animate
- **THEN** the car loads and drives without an error
