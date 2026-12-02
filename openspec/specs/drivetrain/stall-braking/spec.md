# drivetrain/stall-braking Specification

## Purpose

Defines what a stall does to the car's speed: how strongly a stalled car slows, that it comes to rest without rolling backwards, that the brake fades with clutch engagement and near a standstill, and that an engine stopped with the key is not affected. The stall condition itself, its grace period and everything that happens to torque and RPM are defined by `drivetrain/engine-stalling` and are unchanged.

## Requirements

### Requirement: A stalled car sheds speed quickly

When the engine is stalled, a forward or reverse gear is selected and the clutch is engaged, the drivetrain SHALL apply a braking force opposing travel of `stall_braking_force` (`12000 N`), so the car comes to a standstill in about half a second from `20 km/h` instead of coasting.

#### Scenario: Stall from a roll
- **WHEN** the engine stalls with the car moving at `20 km/h` in 6th gear
- **THEN** the car decelerates at about `10 m/s²` and reaches a standstill within about one second

#### Scenario: Stall from braking
- **WHEN** the engine stalls while the driver is braking to a stop in 3rd gear
- **THEN** the stall braking adds to the pedal brake and the car stops without rolling on

### Requirement: The stall brake fades out at a standstill

The stall braking force SHALL scale with road speed and fade to zero below `stall_braking_epsilon` (`0.5 m/s`), so it cannot reverse the car or make it oscillate around zero.

#### Scenario: Coming to rest
- **WHEN** the stalled car has been slowed to a standstill
- **THEN** it stays stopped, with no backwards motion and no speed oscillation

### Requirement: The stall brake follows clutch engagement

The stall braking force SHALL scale with clutch engagement, and SHALL NOT be applied in neutral, so holding the clutch in or selecting neutral after a stall lets the car roll freely.

#### Scenario: Clutch held in after a stall
- **WHEN** the engine has stalled and the driver depresses the clutch
- **THEN** the stall braking disappears and the car coasts on resistance alone

#### Scenario: Neutral after a stall
- **WHEN** neutral is selected after a stall
- **THEN** no stall braking force is applied, exactly as in neutral today

### Requirement: A key-off engine does not brake

Only a stall SHALL apply the stall braking force. An engine stopped with `engine_start_stop` SHALL keep the existing behaviour: no drive force, no engine braking and no stall braking.

#### Scenario: Switching the engine off while rolling
- **WHEN** the driver switches the engine off at `30 km/h` in 3rd gear
- **THEN** the car loses speed only to rolling resistance and drag, as before

#### Scenario: Restart clears the stall brake
- **WHEN** a stalled engine is restarted with `engine_start_stop`
- **THEN** the stall braking force is gone and the car drives or coasts normally
