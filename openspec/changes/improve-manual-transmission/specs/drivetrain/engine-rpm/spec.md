# Spec Delta

## Purpose

Defines how engine speed behaves as a stateful quantity: how it rises and falls, what target it follows with the clutch engaged or released, which value the rev limiter tests, and how an over-rev forced by road speed is handled.

## ADDED Requirements

### Requirement: Engine RPM changes gradually

The system SHALL hold engine speed as persistent state that moves from its current value toward a target over time, at a rate set by the `rpm_response` export, instead of being assigned the target directly.

#### Scenario: Steady throttle from idle
- **WHEN** the engine is running, the clutch is released, and full throttle is applied from `idle_rpm`
- **THEN** engine speed rises toward the free-rev target over several physics frames rather than reaching it in one frame

#### Scenario: Throttle released
- **WHEN** throttle returns to zero while the engine is running with the clutch released
- **THEN** engine speed falls back toward `idle_rpm` gradually and does not drop below it

#### Scenario: Response rate is configurable
- **WHEN** `rpm_response` is set to a higher value
- **THEN** engine speed reaches its target in fewer frames, and setting it to a very large value makes the change effectively immediate

### Requirement: Free-revving target

With the clutch released or the transmission in neutral, the engine speed target SHALL be a value between `idle_rpm` and `redline_rpm` determined by throttle, using the exported idle and redline values rather than fixed numbers.

#### Scenario: Idle with no throttle
- **WHEN** the engine is running, the clutch is released, and no throttle is applied
- **THEN** engine speed settles at `idle_rpm`

#### Scenario: Partial throttle
- **WHEN** throttle is held at half
- **THEN** engine speed settles near the midpoint between `idle_rpm` and `redline_rpm`

#### Scenario: Running engine stays in range
- **WHEN** the engine is running in any state
- **THEN** displayed engine speed never rises above `redline_rpm`, and once the engine has started it does not settle below `idle_rpm`

### Requirement: Engine speed linked to wheel speed

While the clutch is engaged and a gear is selected, the engine speed target SHALL be the driveline speed `wheel_rpm * |gear_ratio| * final_drive`, so engine speed tracks road speed through the selected gear.

#### Scenario: Accelerating in gear
- **WHEN** the car accelerates in a forward gear with the clutch fully engaged
- **THEN** engine speed follows the computed driveline speed for that gear and `final_drive`

#### Scenario: Driveline speed below idle
- **WHEN** the car is stationary in a forward gear with the clutch fully engaged and the engine running
- **THEN** engine speed holds at `idle_rpm` rather than dropping to zero, because stalling is not modelled in this change

#### Scenario: Intermediate clutch engagement
- **WHEN** clutch engagement is between fully released and fully engaged
- **THEN** the engine speed target blends between the free-revving target and the driveline speed in proportion to engagement

### Requirement: Rev limiter tests the speed the engine is forced to turn

The system SHALL cut drive torque when the governing engine speed reaches `redline_rpm`, where the governing speed is the wheel-coupled speed `|gear_ratio * final_drive| * wheel_rpm` blended toward the held engine speed in proportion to clutch engagement. The limiter SHALL NOT be escaped by road speed forcing the engine to turn faster than the held value.

#### Scenario: Reaching the redline in neutral
- **WHEN** engine speed reaches `redline_rpm` at full throttle in neutral
- **THEN** drive torque drops to zero, engine speed stops rising, and it falls once throttle is reduced

#### Scenario: Redline reached by road speed
- **WHEN** the clutch is fully engaged and road speed in the selected gear implies a wheel-coupled speed at or above `redline_rpm`
- **THEN** drive torque is zero even though the held engine speed has not been smoothed above `redline_rpm`

#### Scenario: Governing speed with the clutch released
- **WHEN** clutch engagement is `0.0`
- **THEN** the governing speed is the held engine speed, so a free-revving engine is limited by its own speed rather than by wheel speed

#### Scenario: Limiter is not active below the redline
- **WHEN** the governing engine speed is below `redline_rpm`
- **THEN** the limiter does not affect drive torque

### Requirement: Over-rev from road speed is braked

While the governing engine speed is above `redline_rpm` and the clutch is engaged, the system SHALL apply no drive torque and SHALL apply an engine-braking force at the wheels opposing rotation, proportional to how far the governing speed exceeds `redline_rpm` and scaled by clutch engagement.

#### Scenario: Over-revving in a low gear
- **WHEN** the car is held in 1st gear above the speed its gearing allows at `redline_rpm`
- **THEN** drive torque is zero and a braking force proportional to the overspeed acts to slow the car toward the redline

#### Scenario: Just at the redline
- **WHEN** the governing engine speed equals `redline_rpm`
- **THEN** no over-rev braking is applied, only the drive torque cut

#### Scenario: Released clutch while over the redline
- **WHEN** the clutch is fully released and the driveline is turning above `redline_rpm`
- **THEN** no braking force is transmitted to the wheels, because the clutch transmits nothing

#### Scenario: Over-rev while rolling backwards
- **WHEN** the car is rolling backwards and the driveline speed in a forward gear is above `redline_rpm`
- **THEN** the braking force opposes the backwards motion instead of pushing the car further backwards

#### Scenario: Braking scales with the gear
- **WHEN** the same overspeed occurs in a low gear and in a high gear
- **THEN** the braking force is larger in the low gear, because the same engine braking torque is multiplied by that gear's driveline ratio

### Requirement: Stopped engine reads zero

When the engine is not running, the engine speed target SHALL be zero and the reported engine speed SHALL settle to zero, so the dashboard shows a stopped engine.

#### Scenario: Engine switched off
- **WHEN** the engine is switched off while running
- **THEN** engine speed falls toward zero instead of jumping there, and no torque is transmitted meanwhile
