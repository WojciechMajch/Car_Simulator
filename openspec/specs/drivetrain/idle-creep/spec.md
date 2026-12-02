# drivetrain/idle-creep Specification

## Purpose

Defines idle creep: with the engine idling in 1st gear, releasing the clutch moves the car forward at walking pace instead of stalling it. Covers the creep condition, the speed it settles at, the engine-speed floor that stands in for clutch slip, and where creep does not apply.

## Requirements

### Requirement: 1st gear creeps forward at idle

With the engine running, 1st gear selected, the throttle closed and the clutch released, the drivetrain SHALL apply a forward wheel force of up to `creep_force` (`2500 N`) below `creep_speed` (`8 km/h`), so the car pulls away from rest and settles at about `8 km/h` without any throttle input.

#### Scenario: Releasing the clutch at rest
- **WHEN** the car stands still in 1st gear with the engine idling and the driver releases the clutch without pressing `accelerate`
- **THEN** the car moves forward and settles at about `8 km/h`

#### Scenario: Creep speed
- **WHEN** the car has been creeping for several seconds on level ground
- **THEN** road speed reads about `8 km/h` (`7.6-8.0 km/h`) and stays there

### Requirement: Creep does not stall the engine

While creeping, the engine SHALL turn at least at the driveline speed of `creep_speed` (`1156 RPM` in 1st), standing in for the clutch slip this model does not have, so engine speed stays above `stall_rpm` and the engine keeps running.

#### Scenario: Engine speed while creeping
- **WHEN** the car is creeping in 1st with no throttle
- **THEN** engine speed reads about `1130-1160 RPM`, above `idle_rpm`, and the engine does not stall

#### Scenario: Creep from a standstill
- **WHEN** the clutch is released from rest in 1st at idle
- **THEN** engine speed never falls below `stall_rpm` for `stall_duration` and no stall occurs

### Requirement: Pressing the throttle leaves creep behind

Creep SHALL apply only at or below `creep_max_throttle` (`0.05`), so any real throttle input uses the normal drive force instead of adding to it.

#### Scenario: Full-throttle launch
- **WHEN** the driver holds `accelerate` and releases the clutch from rest in 1st
- **THEN** the wheel force is the normal `5400 N` and creep contributes nothing

### Requirement: Creep is 1st gear only

Creep SHALL apply only in the first forward gear. Reverse, neutral and 2nd-6th SHALL behave exactly as before.

#### Scenario: Reverse at rest
- **WHEN** reverse is selected at rest with the engine idling and the clutch released
- **THEN** no creep force is applied and the engine stalls as before

#### Scenario: 2nd gear at rest
- **WHEN** 2nd gear is selected at rest with the engine idling and the clutch released
- **THEN** no creep force is applied and the engine stalls as before

### Requirement: Creep fades in below its speed

The creep force SHALL fade out over `creep_fade_band` (`0.7 km/h`) below `creep_speed`, so the car eases into its creep speed rather than overshooting and oscillating.

#### Scenario: Settling at creep speed
- **WHEN** the car approaches `8 km/h` under creep
- **THEN** the creep force falls toward zero and the car holds a steady speed without surging
