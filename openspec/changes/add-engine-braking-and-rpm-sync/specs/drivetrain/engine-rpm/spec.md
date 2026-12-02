# Spec Delta

## ADDED Requirements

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
