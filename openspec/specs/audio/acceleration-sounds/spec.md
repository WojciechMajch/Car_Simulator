# audio/acceleration-sounds Specification

## Purpose

Defines the acceleration sound lanes: the light lane and the hard lane, both with the same attack / held loop / release structure, which lane the selected acceleration mode makes audible, and the rule that the sounds are presentation only.

## Requirements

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

### Requirement: The acceleration sounds are presentation only

The lanes SHALL NOT change driving behaviour.

#### Scenario: Driving with acceleration sounds
- **WHEN** any acceleration track plays
- **THEN** engine torque, wheel force, RPM, gear selection, braking and the dashboard values are exactly as they would be without sound

### Requirement: Pressing the accelerator starts the attack track

When the engine is running, the system SHALL play the selected lane's attack track from its beginning as the `accelerate` input rises above `throttle_threshold`.

#### Scenario: Accelerating from a standstill
- **WHEN** the engine is running and `accelerate` is pressed
- **THEN** the attack track plays from its start, and neither the loop track nor the release track plays

#### Scenario: Pressing again while the release track plays
- **WHEN** `accelerate` is pressed again during the release track
- **THEN** the release track stops and the attack track plays from its start

#### Scenario: Input below the threshold
- **WHEN** the `accelerate` input is at or below `throttle_threshold`
- **THEN** no acceleration track starts

### Requirement: The loop follows the attack track while the accelerator is held

The system SHALL start the selected lane's loop track when the attack track finishes, and SHALL repeat it for as long as `accelerate` stays held, advancing on the track's own end rather than a hard-coded duration.

#### Scenario: The attack track ends
- **WHEN** the attack track finishes while `accelerate` is still held
- **THEN** the loop track plays from its start

#### Scenario: Holding the accelerator
- **WHEN** `accelerate` is held for longer than the loop track's length
- **THEN** the loop track repeats for as long as the input is held, with no one-shot silence at the seam, and no track from the other lane sounds

#### Scenario: The loop flag is lost
- **WHEN** the loop track reaches its end while `accelerate` is still held and the stream's own loop does not restart it
- **THEN** the loop track plays again from its start, so the lane never falls silent under a held accelerator

#### Scenario: The attack track has no stream
- **WHEN** the attack player has no stream assigned
- **THEN** the loop track starts immediately, so the lane cannot stall on silence

### Requirement: Releasing the accelerator plays the release track

The system SHALL stop the attack or loop track and play the selected lane's release track as the `accelerate` input falls to or below `throttle_threshold`.

#### Scenario: Releasing after the loop started
- **WHEN** `accelerate` is released while the loop track plays
- **THEN** the loop track stops and the release track plays from its start

#### Scenario: Releasing during the attack track
- **WHEN** `accelerate` is released while the attack track plays
- **THEN** the attack track stops, the release track plays, and the loop track never starts

#### Scenario: The release track has no stream
- **WHEN** the release player has no stream assigned and the accelerator is released
- **THEN** every acceleration track stops and nothing else plays, so no loop is left running

### Requirement: The idle loop yields while a lane sounds

The idle loop SHALL stop when the acceleration lane starts, so only the acceleration tracks are heard while the accelerator is held, and it SHALL start again when the release track finishes.

#### Scenario: Accelerating from idle
- **WHEN** `accelerate` is pressed while the engine is running and the idle loop is playing
- **THEN** the idle loop stops and the attack track plays, so no idle sound is heard under the acceleration

#### Scenario: Releasing back to idle
- **WHEN** the release track finishes
- **THEN** the idle loop starts again from its beginning, because the engine is still running

#### Scenario: A short tap
- **WHEN** `accelerate` is tapped and released during the attack track
- **THEN** the release track plays with no idle sound under it, and the idle loop returns when the release track finishes

#### Scenario: Start sequence in progress
- **WHEN** the accelerator is held while the crank or ignition track is playing
- **THEN** those tracks are not interrupted; the idle loop that follows them simply waits until the lane releases

### Requirement: The lanes are silent when the engine is not running

The acceleration tracks SHALL stop when the engine leaves the running state, whether by the ignition key or by a stall.

#### Scenario: Switching the engine off while accelerating
- **WHEN** the engine is switched off with `engine_start_stop` while an acceleration track plays
- **THEN** every acceleration track stops

#### Scenario: The engine stalls while accelerating
- **WHEN** the engine stalls while an acceleration track plays
- **THEN** every acceleration track stops, without the driver releasing the accelerator

#### Scenario: Restarting with the accelerator held
- **WHEN** the engine is started again while `accelerate` is still held
- **THEN** the attack track plays from its start, as for any other press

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
