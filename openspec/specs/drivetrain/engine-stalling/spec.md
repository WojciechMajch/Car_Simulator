# drivetrain/engine-stalling Specification

## Purpose

Defines when the engine stalls, how long a low reading must last before it counts, what a stall does to torque, engine speed and the car, and how the engine is restarted. Shift rules, gear selection, engine braking and the rev limiter are unchanged and not described here.

## Requirements

### Requirement: The engine stalls when it is dragged below stall speed

When the engine is running and the clutch couples it to the driveline, engine speed SHALL be allowed to fall below `idle_rpm`. If it stays below `stall_rpm` (`900 RPM`) for `stall_duration` (`0.25 s`), the engine SHALL stall: it stops running and emits `engine_stalled`.

#### Scenario: Clutch dumped in a tall gear at walking pace
- **WHEN** the car rolls at a speed whose driveline speed in the selected gear is below `900 RPM`, the clutch is engaged and the throttle is closed
- **THEN** engine speed falls through `idle_rpm` and the engine stalls within about `0.25 s`

#### Scenario: Braking to a stop in gear
- **WHEN** the car brakes to a standstill in 2nd gear or higher with the clutch engaged
- **THEN** engine speed follows the falling driveline speed down and the engine stalls before the car stops

#### Scenario: Lugging below a gear's band minimum
- **WHEN** the car coasts at less than a gear's band minimum with no throttle
- **THEN** engine speed drops toward the driveline speed and the stall rule applies

### Requirement: A short dip is not a stall

Engine speed SHALL have to stay below `stall_rpm` for the whole `stall_duration` before the engine stalls, so a single frame of dip, the rise from a start, or a momentary clutch transition does not switch the engine off.

#### Scenario: Recovery inside the grace period
- **WHEN** engine speed dips below `stall_rpm` and rises above it again within `stall_duration`
- **THEN** the engine keeps running and the grace timer resets

### Requirement: Only a coupled engine can stall

A free-revving engine SHALL NOT stall: with the transmission in neutral, or with the clutch below engagement, engine speed is not pulled below `idle_rpm`, and no stall is detected.

#### Scenario: Idling in neutral
- **WHEN** the engine runs in neutral with no throttle
- **THEN** engine speed settles at `idle_rpm` and the engine keeps running indefinitely

#### Scenario: Clutch held in
- **WHEN** the engine runs with the clutch fully depressed
- **THEN** engine speed settles at `idle_rpm` and the engine keeps running

### Requirement: A held throttle supports the engine against the clutch

The lower bound on the engine-speed target while running SHALL be `throttle_support_rpm * throttle` instead of `idle_rpm`, so throttle applied at a standstill holds the engine at roughly `1500 RPM` at full throttle and lets the car pull away without stalling.

#### Scenario: Full-throttle launch from rest
- **WHEN** the clutch is released from rest in 1st gear with full throttle
- **THEN** engine speed settles near `1500 RPM` while the car starts moving, and the engine does not stall

#### Scenario: Closed-throttle release from rest
- **WHEN** the clutch is released from rest in 2nd gear or higher with no throttle
- **THEN** engine speed falls to the driveline speed and the engine stalls

In 1st gear the idle creep of `drivetrain/idle-creep` replaces this: the car moves off at about `8 km/h` and the engine keeps running.

### Requirement: A stalled engine makes no torque and runs down to zero

A stalled engine SHALL make no torque and run down to zero: `is_engine_running()` is false, `is_torque_allowed()` is false, engine braking is `0 N`, engine speed decays to `0 RPM`, and the engine reports `is_stalled()` so the drivetrain can brake the car. The car SHALL lose speed quickly under the stall braking force of `drivetrain/stall-braking` and come to a standstill.

#### Scenario: Force after a stall
- **WHEN** the engine has stalled with a forward gear selected and the throttle held
- **THEN** the drive force is `0 N`, the stall braking force opposes travel, and the gear stays selected

#### Scenario: Dashboard after a stall
- **WHEN** the engine has stalled
- **THEN** the RPM label reads `0` and the gear label keeps showing the selected gear

#### Scenario: The car comes to a stop
- **WHEN** the engine stalls while the car is rolling
- **THEN** the car brakes to a standstill and stays stopped

### Requirement: Restarting is a separate action

Only the `engine_start_stop` action SHALL start a stalled engine. Restarting in 2nd gear or higher with the clutch engaged and no throttle SHALL stall the engine again, because the driveline is still below `stall_rpm`; in 1st the car creeps instead, per `drivetrain/idle-creep`.

#### Scenario: Restart with the clutch in
- **WHEN** the engine has stalled and the driver starts it with the clutch depressed or in neutral
- **THEN** engine speed rises to `idle_rpm` and the engine keeps running

#### Scenario: Restart in gear at rest
- **WHEN** the engine has stalled and the driver starts it in 2nd gear with the clutch engaged and no throttle
- **THEN** the engine stalls again within `stall_duration`
