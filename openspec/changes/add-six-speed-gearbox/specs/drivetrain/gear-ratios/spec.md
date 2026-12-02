# Spec Delta

## Purpose

Defines the six-speed forward gear set: how many forward gears exist, the speed each reaches at the redline, how consistently the steps drop engine speed, the top speed the gearbox allows, and how drive force is distributed across the gears. Selection rules, shift admission and shift timing are unchanged and not described here.

## ADDED Requirements

### Requirement: Six forward gears and one reverse gear

The gearbox SHALL provide a reverse gear, neutral and six forward gears, displayed as `1` to `6`, and SHALL allow sequential shifts in both directions between them.

#### Scenario: Gear labels
- **WHEN** the driver selects each forward gear in turn
- **THEN** the gear name reads `1`, `2`, `3`, `4`, `5`, `6`

#### Scenario: Top gear
- **WHEN** the driver requests an upshift while 6th gear is selected
- **THEN** the shift is rejected and 6th stays selected

#### Scenario: Sequential selection
- **WHEN** the driver shifts up six times from 1st with an accepted clutch and speed for each gear
- **THEN** each shift selects the next forward gear and none is skipped

#### Scenario: Reverse
- **WHEN** reverse is selected
- **THEN** it uses the unchanged ratio, so reversing behaves as before

### Requirement: 1st gear is a launch gear

1st gear SHALL reach `redline_rpm` at or below `50 km/h`, so it cannot be held at the speeds the car cruises at.

#### Scenario: 1st gear at the redline
- **WHEN** the car accelerates from rest in 1st gear at full throttle
- **THEN** the limiter intervenes by about `49 km/h`

#### Scenario: Cruising speed in 1st
- **WHEN** the car is at `60 km/h` with 1st gear selected
- **THEN** the driveline speed is above `redline_rpm`, so 1st is not a usable gear at that speed

### Requirement: Gears are evenly spaced

Each forward gear's ratio SHALL be about `1.29` to `1.32` times the next one, so an upshift at `redline_rpm` drops engine speed to between `4800` and `5100 RPM`.

#### Scenario: Upshift at the redline
- **WHEN** any upshift from 1st to 6th is made at `redline_rpm`
- **THEN** engine speed converges to roughly `5000 RPM`, within the stated band

#### Scenario: Downshift at the redline of the lower gear
- **WHEN** a downshift is made at the lower gear's redline speed
- **THEN** engine speed rises by the same step, about `1.30` times

### Requirement: Top speed is unchanged

6th gear SHALL use the ratio the old 4th gear used, so the redline speed in top gear remains about `183 km/h` and `max_speed` still suppresses drive force above `180 km/h`.

#### Scenario: Top gear at the redline
- **WHEN** the car reaches `redline_rpm` in 6th gear
- **THEN** road speed is about `183 km/h`

#### Scenario: Maximum speed cap
- **WHEN** the car is at or above `max_speed`
- **THEN** drive force is suppressed exactly as before

### Requirement: Drive force scales with the ratio relative to 1st

The full-throttle wheel force in each gear SHALL be `max_engine_force` multiplied by that gear's ratio divided by 1st gear's ratio, so peak force stays in 1st and every higher gear is proportionally weaker.

#### Scenario: Peak force in 1st
- **WHEN** 1st gear is selected at full throttle
- **THEN** the wheel force is `max_engine_force`, unchanged from before

#### Scenario: Upper gears
- **WHEN** 6th gear is selected at full throttle
- **THEN** the wheel force is about `1440 N` at the defaults, because its ratio is `1.2` against 1st gear's `4.5`
