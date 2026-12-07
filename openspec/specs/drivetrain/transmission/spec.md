# drivetrain/transmission Specification

## Purpose

Defines gear selection, naming and shift rules, and the single conversion of gear ratios and final drive into both engine speed and wheel force. How drive torque is cut at the rev limit and how an over-rev is braked are defined in `drivetrain/engine-rpm`; the resistance forces that oppose the resulting drive force are defined in `drivetrain/resistance`; the per-gear force blend is defined in `drivetrain/gear-force-compensation`.

## Requirements

### Requirement: One driveline ratio for RPM and force

The system SHALL compute a single driveline ratio per selected gear from `gear_ratios[current_gear] * final_drive` and SHALL use that same value for both the engine-speed link and the wheel-force conversion.

#### Scenario: Forward gear
- **WHEN** a forward gear is selected
- **THEN** engine speed uses `|ratio| * final_drive` and the applied force scales with the same magnitude, in the direction of travel

#### Scenario: Reverse gear
- **WHEN** reverse is selected
- **THEN** the force direction is reversed and engine speed uses the magnitude of the negative ratio

#### Scenario: Neutral
- **WHEN** neutral is selected
- **THEN** the driveline ratio is zero, no force is applied, and engine speed is not linked to wheel speed

#### Scenario: Changing final drive
- **WHEN** `final_drive` is changed
- **THEN** the speed reachable at `redline_rpm` in every gear changes accordingly, while full-throttle force in the lowest forward gear is unchanged

### Requirement: Gear names derived from the ratio list

The system SHALL derive the displayed gear name from `gear_ratios` — `R` for an index with a negative ratio, `N` for zero, and consecutive numbers from 1 for positive ratios in list order — instead of a fixed name list.

#### Scenario: Neutral displayed
- **WHEN** the selected gear index holds a ratio of `0.0`
- **THEN** the dashboard shows `N`

#### Scenario: Reverse displayed
- **WHEN** the selected gear index holds a negative ratio
- **THEN** the dashboard shows `R`

#### Scenario: Forward gears numbered
- **WHEN** the selected index is the second positive ratio in the list
- **THEN** the dashboard shows `2`

#### Scenario: Ratio list extended
- **WHEN** an additional positive ratio is appended to `gear_ratios`
- **THEN** it is selectable and named with the next forward number without any other change

### Requirement: Gear selection stays within the ratio list

The system SHALL NOT select a gear index outside the bounds of `gear_ratios`, and SHALL leave the gear unchanged when a shift request would exceed either end.

#### Scenario: Shifting up from the top gear
- **WHEN** a shift up is requested while the highest index is selected
- **THEN** the gear stays at the highest index and no other state changes

#### Scenario: Shifting down from the lowest index
- **WHEN** a shift down is requested while the lowest index is selected
- **THEN** the gear stays at the lowest index

### Requirement: Shifts take time and interrupt torque

A gear change SHALL occupy a configurable shift time, during which zero torque is transmitted and no force is applied, after which normal force for the new gear resumes.

#### Scenario: During the shift
- **WHEN** a gear change has just been accepted and the shift time has not elapsed
- **THEN** the newly selected gear is reported, and wheel force and engine torque are zero

#### Scenario: After the shift
- **WHEN** the shift time has elapsed
- **THEN** force for the new gear is available again without any further input

### Requirement: Unsafe shifts are rejected

The system SHALL reject a shift that would engage reverse while the car is rolling forward faster than a configurable limit, and SHALL reject any shift whose resulting driveline speed would exceed `redline_rpm`.

#### Scenario: Reverse at forward speed
- **WHEN** reverse is requested while forward speed exceeds the reverse shift limit
- **THEN** the gear stays as it was and the request is reported as rejected

#### Scenario: Downshift over the redline
- **WHEN** a downshift is requested in a gear whose driveline speed at the current road speed would exceed `redline_rpm`
- **THEN** the gear stays as it was and the request is reported as rejected

#### Scenario: Safe downshift
- **WHEN** a downshift is requested and the resulting driveline speed is below `redline_rpm`
- **THEN** the shift is accepted subject to the clutch threshold and shift timing

### Requirement: Force derived without fixed divisors

Full-throttle force in a gear SHALL be `max_engine_force` scaled by the ratio of that gear's driveline ratio to the lowest forward gear's driveline ratio, with no literal divisor in the calculation. The result SHALL then be multiplied by the gear force compensation of `drivetrain/gear-force-compensation`.

#### Scenario: Lowest forward gear at full throttle
- **WHEN** the lowest forward gear is selected at full throttle with the clutch fully engaged
- **THEN** the applied force equals `max_engine_force` as tuned in the exports, because the compensation factor is `1.0` in that gear

#### Scenario: Higher gear at full throttle
- **WHEN** a forward gear with ratio `2.1` is selected while the lowest forward gear's ratio is `3.2`
- **THEN** the force is `max_engine_force * 2.1 / 3.2` before the gear force compensation is applied

#### Scenario: Maximum speed limit still applies
- **WHEN** forward speed reaches `max_speed`
- **THEN** no further drive force is applied to the car, while resistance forces continue to act

#### Scenario: Drive force while over-revving
- **WHEN** the driveline speed for the selected gear exceeds `redline_rpm` with the clutch engaged
- **THEN** the drive force for that gear is zero and the over-rev braking of `drivetrain/engine-rpm` applies instead
