# Spec Delta

## Purpose

Extends the acceleration sound lanes to both modes: the hard lane has the same structure as the light one, and the selected acceleration mode decides which lane sounds.

## MODIFIED Requirements

### Requirement: The selected acceleration mode chooses the lane

The `accelerate` input SHALL drive exactly one lane: the light lane in light acceleration and the hard lane in hard acceleration. Both lanes SHALL keep the attack / held loop / release structure, and a lane that is not selected SHALL be silent.

#### Scenario: Light acceleration selected
- **WHEN** light acceleration is selected and `accelerate` is pressed
- **THEN** the light attack, loop and release tracks sound, and no hard track does

#### Scenario: Hard acceleration selected
- **WHEN** hard acceleration is selected and `accelerate` is pressed
- **THEN** the hard attack, loop and release tracks sound, and no light track does

#### Scenario: Switching mode with no throttle
- **WHEN** `Ctrl` is pressed with `accelerate` released
- **THEN** nothing is heard until `accelerate` is pressed again, and then the newly selected lane sounds

#### Scenario: Idle with the accelerator up
- **WHEN** `accelerate` is not held and the engine is running
- **THEN** the idle loop plays and neither lane does

#### Scenario: Reversing
- **WHEN** the driver accelerates in reverse with the `reverse` input
- **THEN** neither lane plays, because both answer the `accelerate` input only

### Requirement: Only light acceleration exists, and the sounds are presentation only

Replaced by "The selected acceleration mode chooses the lane" for lane selection. The remaining part still holds: the lanes SHALL NOT change driving behaviour.

#### Scenario: Driving with acceleration sounds
- **WHEN** any acceleration track plays
- **THEN** engine torque, wheel force, RPM, gear selection, braking and the dashboard values are exactly as they would be without sound

## ADDED Requirements

### Requirement: The hard lane has the same structure as the light lane

The hard lane SHALL play its attack track on the rising throttle edge, repeat its loop track while the throttle is held, and play its release track on the falling edge, advancing on each track's own end rather than a hard-coded duration.

#### Scenario: Holding the accelerator in hard mode
- **WHEN** `accelerate` is held in hard acceleration until after the hard attack track ends
- **THEN** the hard loop track repeats for as long as the input is held, with no light track or idle loop under it

#### Scenario: Releasing the accelerator in hard mode
- **WHEN** `accelerate` is released in hard acceleration
- **THEN** the hard release track plays, and when it finishes the idle loop starts again because the engine is still running

#### Scenario: Tapping in hard mode
- **WHEN** `accelerate` is tapped and released during the hard attack track
- **THEN** the hard release track plays and the hard loop track never starts

#### Scenario: The engine is not running
- **WHEN** the engine is switched off or stalls while a hard track plays
- **THEN** every hard track stops, as the light lane already does

### Requirement: A mode change mid-hold starts the newly selected lane

Switching mode while `accelerate` is held SHALL silence the current lane and start the newly selected lane's attack track, so the sound never stays on the mode that is no longer selected.

#### Scenario: Switching from light to hard while accelerating
- **WHEN** `Ctrl` is pressed while `accelerate` is held in light acceleration
- **THEN** the light track stops and the hard attack track plays from its start, followed by the hard loop while the input stays held

#### Scenario: Switching back without releasing
- **WHEN** `Ctrl` is pressed again without releasing `accelerate`
- **THEN** the hard track stops and the light attack track plays from its start

#### Scenario: The deselected lane forgets the throttle
- **WHEN** a lane is deselected while the throttle is held and later reselected with the throttle still held
- **THEN** it starts its attack track rather than resuming the loop it left
