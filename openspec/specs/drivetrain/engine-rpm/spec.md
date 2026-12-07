# drivetrain/engine-rpm Specification

## Purpose

Defines how engine speed behaves as a stateful quantity: how it rises and falls, what target it follows with the clutch engaged or released, which value the rev limiter tests, and how an over-rev forced by road speed is handled.

## Requirements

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

### Requirement: Engine speed falls faster than it rises

The system SHALL move engine speed toward a lower target at a separate, faster convergence rate (`rpm_fall_response`, default `8.0`) than it uses for a rising target (`rpm_response`, default `3.0`), so releasing the accelerator drops the needle promptly instead of letting it hang.

#### Scenario: Throttle released in neutral
- **WHEN** the throttle is released with the engine running, the clutch released and engine speed at `redline_rpm`
- **THEN** engine speed falls toward `idle_rpm` at `rpm_fall_response`, reaching idle noticeably sooner than it took to rise

#### Scenario: Coupled running is unaffected
- **WHEN** the clutch is engaged and the engine is following the driveline down
- **THEN** engine speed still converges at `coupled_rpm_response`, so the fall rate is set by the wheels as before

#### Scenario: Engine switched off
- **WHEN** the engine is switched off while running
- **THEN** engine speed falls toward zero at `rpm_fall_response` rather than `rpm_response`

#### Scenario: Rising is unchanged
- **WHEN** the target is above the current engine speed
- **THEN** engine speed still converges at `rpm_response`, so a rise is not made abrupt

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
- **THEN** engine speed holds at `idle_rpm` rather than dropping to zero, except where `drivetrain/idle-creep` and `drivetrain/engine-stalling` define creep and stall behaviour

#### Scenario: Intermediate clutch engagement
- **WHEN** clutch engagement is between fully released and fully engaged
- **THEN** the engine speed target blends between the free-revving target and the driveline speed in proportion to engagement

### Requirement: A shift synchronises engine speed to the selected gear

From the moment a gear change is accepted until the clutch is fully engaged after it, the system SHALL target the newly selected gear's driveline speed at the coupled response rate, independently of throttle, so an upshift lowers engine speed and a downshift raises it. If that driveline speed is at or below idle, the engine SHALL free-rev instead, because the clutch must slip to launch.

#### Scenario: Upshift
- **WHEN** an upshift is accepted at high engine speed with the throttle held
- **THEN** engine speed falls toward the new gear's driveline speed and stays there through the clutch release instead of rising toward the redline

#### Scenario: Downshift
- **WHEN** a downshift is accepted at a road speed below the new gear's redline speed
- **THEN** engine speed rises toward the new gear's driveline speed and stays there through the clutch release instead of settling at idle

#### Scenario: Throttle position
- **WHEN** the same shift is made with the throttle held and with the throttle closed
- **THEN** engine speed moves in the same direction, because the selected gear, not throttle, sets the target during the shift

#### Scenario: Clutch re-engagement after a shift
- **WHEN** the clutch is released after an accepted shift while the driveline speed is above idle
- **THEN** engine speed remains at the new gear's driveline speed instead of flaring with the throttle held or dipping with it closed

#### Scenario: Launch from rest
- **WHEN** a shift is accepted at a road speed whose driveline speed is at or below idle
- **THEN** the engine free-revs, so the clutch can slip for the launch

#### Scenario: Neutral
- **WHEN** the gear change selects neutral
- **THEN** no driveline target is applied and the engine free-revs as before

#### Scenario: Engine off
- **WHEN** the engine is not running during a shift
- **THEN** engine speed still falls toward zero

### Requirement: Engaged engine speed follows the driveline tightly

While the clutch is engaged, engine speed SHALL converge to the driveline speed at `coupled_rpm_response`, a faster rate than the free-rev `rpm_response`, so the reported engine speed does not lag road speed significantly.

#### Scenario: Accelerating in gear
- **WHEN** the car accelerates steadily in a gear with the clutch fully engaged
- **THEN** engine speed stays close to the driveline speed for that gear instead of trailing it by hundreds of RPM

#### Scenario: Clutch released
- **WHEN** the clutch is fully released and the engine free-revs
- **THEN** engine speed still converges at the slower `rpm_response` rate

### Requirement: Rev limiter tests the speed the engine is forced to turn

The system SHALL cut drive torque when the governing engine speed reaches the active rev limit, where the governing speed is the wheel-coupled speed `|gear_ratio * final_drive| * wheel_rpm` blended toward the held engine speed in proportion to clutch engagement. The limiter SHALL NOT be escaped by road speed forcing the engine to turn faster than the held value.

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

#### Scenario: The light acceleration limit
- **WHEN** light acceleration is selected, per `drivetrain/acceleration-modes`
- **THEN** the limiter tests `light_acceleration_rpm` instead of `redline_rpm`, and the over-rev terms above still use the real redline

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
