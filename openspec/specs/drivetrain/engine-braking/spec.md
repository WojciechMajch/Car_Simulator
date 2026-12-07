# drivetrain/engine-braking Specification

## Purpose

Defines closed-throttle engine braking below the redline: when the drivetrain applies it, how it scales with engine speed, gear and the gear force compensation, and the boundaries that keep it from reversing the car or duplicating the over-rev brake.

## Requirements

### Requirement: Closed-throttle engine braking slows the car

With the engine running, a gear selected, the clutch engaged and the throttle closed, the system SHALL apply a force at the wheels opposing travel, generated from engine drag torque at the current engine speed.

#### Scenario: Lifting off in gear
- **WHEN** the car is rolling forward in a forward gear and the throttle is released with the clutch engaged
- **THEN** a braking force opposes travel, so the car decelerates faster than rolling resistance and drag alone

#### Scenario: Full throttle
- **WHEN** the throttle is fully applied
- **THEN** no engine braking force is applied

#### Scenario: Partial throttle
- **WHEN** the throttle is partly applied
- **THEN** the engine braking force is reduced in proportion to the throttle that is not applied

#### Scenario: Neutral or clutch released
- **WHEN** the transmission is in neutral or the clutch is fully released
- **THEN** no engine braking force reaches the wheels

#### Scenario: Rolling backwards
- **WHEN** the car rolls backwards with the throttle closed and a forward gear selected
- **THEN** the braking force opposes the backwards motion instead of pushing the car further backwards

### Requirement: Engine braking scales with engine speed

The engine drag torque SHALL rise linearly with engine speed, from zero at zero speed to `engine_braking_torque_at_redline` at `redline_rpm`.

#### Scenario: High engine speed
- **WHEN** the engine is near `redline_rpm` with the throttle closed
- **THEN** the drag torque is near its configured maximum

#### Scenario: Idle engine speed
- **WHEN** the engine is idling with the throttle closed
- **THEN** the drag torque is small but non-zero

### Requirement: Engine braking scales with the gear

The force at the wheels SHALL be the drag torque multiplied by the selected gear's driveline ratio, divided by the wheel radius, and scaled by clutch engagement. In a taller forward gear the force SHALL also include the gear force compensation of `drivetrain/gear-force-compensation`, so lifting off sheds speed in every gear.

#### Scenario: Same speed in a low and a high gear
- **WHEN** the same engine speed is held in a low gear and in a high gear
- **THEN** the low gear produces the larger braking force, because its ratio is larger

#### Scenario: Lift off in a tall gear
- **WHEN** the car is in top gear at `3200 RPM` with the clutch engaged and the throttle returns to zero
- **THEN** the car decelerates and engine speed falls at roughly `100 RPM` per second instead of hanging near the held value

#### Scenario: Clutch partially engaged
- **WHEN** the clutch is only partly engaged
- **THEN** the braking force is transmitted in proportion to engagement

### Requirement: Engine braking fades out at a standstill

The braking force SHALL tend to zero as speed tends to zero and SHALL NOT move the car in the opposite direction.

#### Scenario: Coasting to rest in gear
- **WHEN** the car coasts to a stop in gear with the throttle closed
- **THEN** it settles at zero speed without reversing or juddering around zero

### Requirement: Engine braking does not duplicate over-rev braking

Above `redline_rpm` the over-rev braking SHALL be the only braking applied; below it the closed-throttle engine braking applies instead.

#### Scenario: Above the redline
- **WHEN** the governing engine speed is above `redline_rpm` with the clutch engaged
- **THEN** only the over-rev braking force is applied, not both brakes

#### Scenario: During a shift
- **WHEN** a gear change is in progress
- **THEN** no engine braking force is applied, consistent with zero force during a shift
