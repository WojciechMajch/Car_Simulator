# drivetrain/gear-ratios Specification

## Purpose

Defines the six-speed forward gear set by the speed band each gear covers: where the redline arrives, which speeds a gear is usable at without stalling, how the steps are spaced, and the speed cap the gearbox is allowed to reach. Selection rules, shift admission and shift timing are unchanged and not described here.

## Requirements

### Requirement: Each gear reaches the redline at its band maximum

Each forward gear SHALL reach `redline_rpm` at its band maximum, within `1 km/h`:

| Gear | Ratio | Band minimum | Band maximum |
| --- | --- | --- | --- |
| 1 | 4.89 | 0 km/h | 45 km/h |
| 2 | 2.93 | 12 km/h | 75 km/h |
| 3 | 1.91 | 25 km/h | 115 km/h |
| 4 | 1.42 | 40 km/h | 155 km/h |
| 5 | 1.13 | 55 km/h | 195 km/h |
| 6 | 0.96 | 75 km/h | 230 km/h |

#### Scenario: Redline speed in each gear
- **WHEN** the car accelerates at full throttle in gear *n* with the clutch engaged
- **THEN** the limiter intervenes at that gear's band maximum, within `1 km/h`

#### Scenario: 1st gear
- **WHEN** the car accelerates from rest in 1st gear
- **THEN** the limiter intervenes at about `45 km/h`

#### Scenario: Top gear
- **WHEN** the car reaches `redline_rpm` in 6th gear
- **THEN** road speed is about `229 km/h`

### Requirement: A gear's band minimum is above idle

At each forward gear's band minimum the engine speed SHALL be above `idle_rpm` (`900 RPM`), so holding that speed in that gear cannot stall:

| Gear | Engine speed at the band minimum |
| --- | --- |
| 2 | 1039 RPM |
| 3 | 1411 RPM |
| 4 | 1679 RPM |
| 5 | 1837 RPM |
| 6 | 2128 RPM |

#### Scenario: Sitting at a gear's minimum
- **WHEN** the car is held at a gear's band minimum with that gear selected and the clutch engaged
- **THEN** the engine keeps running above `idle_rpm`

#### Scenario: Below a gear's minimum
- **WHEN** the car is slower than a given gear's band minimum with that gear selected and no throttle
- **THEN** engine speed is dragged toward the driveline speed and the stall rule applies

### Requirement: Steps narrow toward top gear

Each forward gear's ratio SHALL be a larger multiple of the next one in the low gears than in the top gears, so the step falls from about `1.67` between 1st and 2nd to about `1.18` between 5th and 6th.

#### Scenario: Step sizes
- **WHEN** the ratios are compared pairwise from 1st to 6th
- **THEN** the steps read `1.67, 1.53, 1.35, 1.26, 1.18`

#### Scenario: Upshift at the redline
- **WHEN** an upshift is made at `6500 RPM`
- **THEN** engine speed lands between `3895 RPM` (1st to 2nd) and `5523 RPM` (5th to 6th)

### Requirement: The speed cap sits above the top gear's redline speed

`max_speed` SHALL be `240 km/h`, above 6th gear's `229 km/h` redline speed, so the cap never prevents 5th or 6th from reaching their band maxima; the car's top speed is limited by drive force against drag instead.

#### Scenario: Top speed in 6th
- **WHEN** the car accelerates in 6th gear at full throttle
- **THEN** drive force balances resistance at about `204 km/h` and `max_speed` does not suppress drive

#### Scenario: Cap still owned by the drivetrain
- **WHEN** road speed is at or above `max_speed`
- **THEN** drive force is suppressed exactly as before

### Requirement: Drive force scales with the ratio relative to 1st

The full-throttle wheel force in each gear SHALL remain `max_engine_force` multiplied by that gear's ratio divided by 1st gear's ratio, so peak force stays in 1st at `5400 N` and every higher gear is proportionally weaker.

#### Scenario: Peak force in 1st
- **WHEN** 1st gear is selected at full throttle
- **THEN** the wheel force is `5400 N`

#### Scenario: Upper gears
- **WHEN** 6th gear is selected at full throttle
- **THEN** the wheel force is about `1060 N`, because its ratio is `0.96` against 1st gear's `4.89`

### Requirement: Reverse is unchanged

Reverse SHALL keep its ratio of `-3.2`, so reversing behaves exactly as before.

#### Scenario: Reverse from rest
- **WHEN** reverse is selected at a standstill with the throttle applied
- **THEN** the car drives backwards with the same force and redline speed as before
