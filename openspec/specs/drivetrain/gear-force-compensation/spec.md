# drivetrain/gear-force-compensation Specification

## Purpose

Defines how the force of a taller forward gear is blended back toward 1st gear's, which terms of the wheel force it applies to, and how much the driveline drags the car down when the throttle is closed.

## Requirements

### Requirement: Taller gears get more wheel force

The system SHALL multiply the drive force of each forward gear by `1 + tall_gear_force_boost * (1 - |driveline_ratio| / first_gear_driveline_ratio)`, so that 1st gear keeps exactly the force its ratio gives, the top gear gets the full boost, and the gears in between are interpolated by how tall they are.

#### Scenario: First gear is unchanged
- **WHEN** the car is in 1st gear at full throttle
- **THEN** the drive force is the same as without the boost, because the ratio fraction is `1.0` and the factor is `1.0`

#### Scenario: Top gear pulls harder than its ratio alone
- **WHEN** the car is in top gear at full throttle with `tall_gear_force_boost = 1.2`
- **THEN** the drive force is `2.2` times the unboosted value for that gear

#### Scenario: The boost is tunable and can be switched off
- **WHEN** `tall_gear_force_boost` is set to `0.0`
- **THEN** the drive force is exactly the proportional-to-ratio value it was before the export existed

### Requirement: The boost does not touch the other force terms

The gear force compensation SHALL apply only to the drive force and the closed-throttle engine-braking force. Idle creep, stall braking, over-rev braking, the light-acceleration scale and the sign of reverse SHALL be unaffected.

#### Scenario: Reverse is not boosted
- **WHEN** the car is in reverse with the clutch engaged
- **THEN** the drive force is the unboosted value for reverse's ratio, so backing up is exactly as strong as the gearing says

#### Scenario: Neutral and creep
- **WHEN** the transmission is in neutral, or idle creep is acting
- **THEN** the compensation factor does not change those forces

#### Scenario: Over-rev braking
- **WHEN** the governing engine speed is above the rev limit and over-rev braking is applied
- **THEN** that braking force is unchanged by the compensation

### Requirement: Closed-throttle engine braking actually sheds speed

With the clutch engaged and the throttle closed, the system SHALL apply an engine-braking force proportional to `engine_braking_torque_at_redline` (default `80.0` N\*m), scaled by engine speed, by the selected gear's driveline ratio and by the gear force compensation, so that lifting off the accelerator slows the car enough for engine speed to fall visibly - including in the taller gears.

#### Scenario: Lift off in a tall gear
- **WHEN** the car is in top gear at 3200 RPM with the clutch engaged and the throttle returns to zero
- **THEN** the car decelerates and engine speed falls at roughly 100 RPM per second instead of hanging near the held value

#### Scenario: Lift off in 1st
- **WHEN** the car is in 1st gear at 3200 RPM and the throttle returns to zero
- **THEN** engine speed falls far faster than in top gear, because the same braking torque is multiplied by 1st gear's much larger ratio

#### Scenario: Stationary car
- **WHEN** the car is at or near a standstill with the throttle closed
- **THEN** engine braking fades out and cannot push the car backwards

### Requirement: Drive force still follows the acceleration mode and the rev limit

The gear force compensation SHALL be combined with, not instead of, the existing drive-force rules: the light-acceleration scale applies to the drive term, torque is cut at the active rev limit, and force is zero in neutral and during a shift.

#### Scenario: Light mode reaches its ceiling in every gear
- **WHEN** the car accelerates at full throttle in light acceleration
- **THEN** engine speed still reaches `light_acceleration_rpm` in every forward gear, only sooner in the taller ones
