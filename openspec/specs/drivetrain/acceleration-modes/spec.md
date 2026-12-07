# drivetrain/acceleration-modes Specification

## Purpose

Defines the two acceleration modes: how the driver switches between them, what each one allows the engine to do, and what the mode is not allowed to change.

## Requirements

### Requirement: The accelerator mode toggles with `Ctrl`

The system SHALL switch between light and hard acceleration on each press of the `toggle_acceleration_mode` action, which is bound to `Ctrl`. Light acceleration SHALL be the mode on launch.

#### Scenario: Switching to hard
- **WHEN** the engine is in light acceleration and `Ctrl` is pressed
- **THEN** hard acceleration is selected, and the engine's rev limit becomes `redline_rpm`

#### Scenario: Switching back to light
- **WHEN** the engine is in hard acceleration and `Ctrl` is pressed
- **THEN** light acceleration is selected, and the engine's rev limit becomes `light_acceleration_rpm`

#### Scenario: Starting up
- **WHEN** the project is launched
- **THEN** light acceleration is selected, because it is the default mode

#### Scenario: Pressing `Ctrl` while the engine is off
- **WHEN** `Ctrl` is pressed with the engine off
- **THEN** the selected mode changes and takes effect when the engine runs again

### Requirement: Light acceleration holds engine speed at 3200 RPM in every gear

While light acceleration is selected, engine speed SHALL NOT exceed `light_acceleration_rpm` (default 3200 RPM), in any gear and at any road speed, and the fuel-cut limiter SHALL fire at that limit rather than a band below it, so the car reaches the full limit in every gear.

#### Scenario: Full throttle in light mode
- **WHEN** `accelerate` is held in light acceleration with the clutch engaged in any gear
- **THEN** engine speed rises to `light_acceleration_rpm` and stays there, and the fuel-cut limiter engages at `light_acceleration_rpm`

#### Scenario: Every gear reaches the limit
- **WHEN** the car is held at full throttle in light acceleration in 1st, then 2nd, and so on to 6th
- **THEN** engine speed reaches `light_acceleration_rpm` in each gear, instead of settling at `light_acceleration_rpm - limiter_band_rpm` in the higher gears

#### Scenario: Free revving in neutral
- **WHEN** the throttle is held in neutral in light acceleration
- **THEN** engine speed settles at `light_acceleration_rpm` instead of the redline

#### Scenario: Already above the light limit
- **WHEN** the car is rolling faster than the current gear's `light_acceleration_rpm` speed, for example after a shift up at speed
- **THEN** the reported engine speed reads `light_acceleration_rpm` and no drive force is applied, so the car coasts down instead of accelerating

### Requirement: The dashboard shows the selected mode

The dashboard SHALL show which acceleration mode is selected, reading the mode from the drivetrain rather than tracking it separately, so it always matches the mode the engine is using.

#### Scenario: Light mode on launch
- **WHEN** the project is launched
- **THEN** the dashboard reads `MODE: LIGHT`

#### Scenario: Switching mode
- **WHEN** `Ctrl` is pressed
- **THEN** the dashboard reads `MODE: HARD` or `MODE: LIGHT` to match the new selection, with no other change to the dashboard

### Requirement: Hard acceleration uses the full rev range

While hard acceleration is selected, engine speed SHALL be limited by `redline_rpm` alone, exactly as the engine behaved before the modes existed.

#### Scenario: Full throttle in hard mode
- **WHEN** `accelerate` is held in hard acceleration
- **THEN** engine speed runs to `redline_rpm`, and the limiter engages at `redline_rpm - limiter_band_rpm`

#### Scenario: Hard mode from the start of a pull
- **WHEN** the driver switches to hard acceleration before pressing the accelerator
- **THEN** the car pulls to the redline, because hard acceleration has no rev ceiling below it and full drive force

### Requirement: Light acceleration is gentler, and the cap stays a rev limit

Light acceleration SHALL scale the drive force by `light_acceleration_force_scale` (default `0.7`) while the engine is below its limit, so it pulls away and builds speed more gently than hard acceleration. The rev limit SHALL remain a limit on engine speed, not on road speed: gearing, clutch behaviour, idle, creep, resistance, engine braking, over-rev braking and stall braking SHALL be identical in both modes.

#### Scenario: Same condition below the limit
- **WHEN** the same gear, throttle and engine speed below `light_acceleration_rpm` are compared in light and hard modes
- **THEN** the light-mode drive force is `light_acceleration_force_scale` times the hard-mode force, and every non-drive term of the force is identical

#### Scenario: Gently reaching the cap
- **WHEN** `accelerate` is held in light acceleration in any gear
- **THEN** the car reaches `light_acceleration_rpm` in that gear, because the reduced force still exceeds resistance at the limit's road speed

#### Scenario: Above the limit
- **WHEN** engine speed reaches the selected mode's limit
- **THEN** the drive force is cut and the car is slowed only by resistance, exactly as the over-rev limiter already behaves at the redline

#### Scenario: Idle and creep
- **WHEN** the throttle is closed in either mode
- **THEN** idle, idle creep and stall behaviour are unchanged, because they do not read the rev limit

#### Scenario: Stalling
- **WHEN** the engine stalls in either mode
- **THEN** the stall behaves exactly as before: no torque, stall braking, and a restart through the ignition key
