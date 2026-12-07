# drivetrain/clutch Specification

## Purpose

Defines the clutch as a continuous engagement value, how it is smoothed from a single input action, and how engagement changes the torque and force the drivetrain delivers to the wheels.

## Requirements

### Requirement: Clutch engagement is a continuous value

The system SHALL represent clutch engagement as a value from `0.0` (fully released) to `1.0` (fully engaged) and SHALL move it gradually toward its target each physics frame at a configurable rate, rather than treating the clutch as a pressed/released flag.

#### Scenario: Pressing the clutch
- **WHEN** the clutch key is held
- **THEN** engagement falls toward `0.0` over several frames, not in a single frame

#### Scenario: Releasing the clutch
- **WHEN** the clutch key is released
- **THEN** engagement rises toward `1.0` over several frames, so the clutch bites progressively

#### Scenario: Endpoints are stable
- **WHEN** engagement has reached `0.0` or `1.0` and the key state does not change
- **THEN** engagement stays at that endpoint without drifting or oscillating

### Requirement: Engagement scales transmitted force

The force delivered to the wheels SHALL be multiplied by clutch engagement, so a released clutch transmits nothing and a fully engaged clutch transmits the full force for the selected gear.

#### Scenario: Fully released clutch
- **WHEN** engagement is `0.0` in any gear with throttle applied
- **THEN** no drivetrain force is applied to the car

#### Scenario: Fully engaged clutch
- **WHEN** engagement is `1.0` in a selected gear with throttle applied
- **THEN** the full gear-appropriate force is applied

#### Scenario: Partial engagement
- **WHEN** engagement is `0.5` in a selected gear with full throttle
- **THEN** roughly half of the full gear-appropriate force is applied

### Requirement: Clutch input is sampled once per frame

The system SHALL read the `clutch` input action once per physics frame and use that single sampled value for both force transmission and shift permission, so the two never disagree.

#### Scenario: Clutch and shift pressed in the same frame
- **WHEN** the clutch key and a shift key are pressed within the same frame
- **THEN** the shift decision uses the same engagement value that the physics step applies

#### Scenario: No second read of the same action
- **WHEN** input is inspected in event callbacks
- **THEN** the `clutch` action is not read outside the physics step

### Requirement: Shift permission follows engagement

The system SHALL permit a gear change only while clutch engagement is at or below a configurable threshold, and SHALL reject a gear change requested above that threshold.

#### Scenario: Shift above the threshold
- **WHEN** a shift is requested while engagement is above the threshold
- **THEN** the requested gear change does not happen and the current gear is kept

#### Scenario: Shift below the threshold
- **WHEN** a shift is requested after enough time has passed for engagement to fall to or below the threshold
- **THEN** the gear change is accepted
