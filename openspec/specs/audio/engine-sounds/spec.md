# audio/engine-sounds Specification

## Purpose

Defines the engine's start-up sound sequence: which track plays on an ignition press, how each stage advances to the next, how the idle track loops, when the sounds are silenced, and how the engine's shut-down track plays.

## Requirements

### Requirement: The ignition press starts the crank track

Pressing the ignition action SHALL play the crank track from its beginning.

#### Scenario: Starting from off
- **WHEN** the engine is not running and the ignition action is pressed
- **THEN** the crank track plays from its start, and neither the ignition track nor the idle track plays

#### Scenario: Pressing the key during another engine track
- **WHEN** the ignition action is pressed while any engine track is playing
- **THEN** that track stops and the crank track plays from its start

### Requirement: The sequence advances when each track finishes

The system SHALL advance the sequence from the end of one track to the start of the next, without relying on hard-coded durations.

#### Scenario: The crank track ends
- **WHEN** the crank track finishes while the start sequence is still active
- **THEN** the ignition track plays from its start

#### Scenario: The ignition track ends
- **WHEN** the ignition track finishes while the start sequence is still active
- **THEN** the idle track starts and the sequence is complete

#### Scenario: A track has no stream
- **WHEN** a stage's player has no stream assigned
- **THEN** that stage is skipped and the sequence moves directly to the next one, so it cannot stall on silence

### Requirement: The idle track loops while the engine runs

The idle track SHALL restart at its own loop point when it reaches the end, for as long as the engine is running and no other engine lane is sounding.

#### Scenario: Idling
- **WHEN** the idle track finishes while the engine is running
- **THEN** it plays again from the loop point, with no one-shot silence

#### Scenario: An acceleration lane sounds
- **WHEN** the acceleration lane is sounding, which only happens while the engine is running
- **THEN** the idle loop stops for as long as that lane sounds, and starts again when the lane's release track finishes

#### Scenario: The loop is configured in the sound data
- **WHEN** the idle sound is loaded
- **THEN** the idle stream's loop property is enabled, so the loop does not depend on a manual setting in the editor

### Requirement: The engine shut-down track plays on every stop

A dedicated shut-down track SHALL play once each time the engine leaves the running state, whether the ignition action stopped it or a stall did.

#### Scenario: Switching the engine off
- **WHEN** the ignition action stops the engine
- **THEN** the shut-down track plays from its start

#### Scenario: The engine stalls
- **WHEN** the engine stalls, which stops it without an ignition press
- **THEN** the shut-down track plays from its start, exactly as it does on a key-off

#### Scenario: The engine stays off
- **WHEN** the engine remains off for several seconds
- **THEN** the shut-down track plays once and is not restarted, because it is a one-shot and the stop is an edge rather than a state

#### Scenario: Starting again before the shut-down track ends
- **WHEN** the ignition action starts the engine while the shut-down track is still sounding
- **THEN** that track stops and the start sequence begins from the crank track

### Requirement: The start-up tracks are silenced when the engine is not running

The crank, ignition and idle tracks SHALL stop when the engine leaves the running state. The shut-down track is the exception: it begins on that same change.

#### Scenario: Switching the engine off
- **WHEN** the ignition action stops the engine
- **THEN** the crank, ignition and idle tracks stop, including the idle loop

#### Scenario: Switching the engine off mid-sequence
- **WHEN** the engine is switched off during the crank or ignition track
- **THEN** the playing track stops and the sequence does not advance to the next track

#### Scenario: The engine stalls
- **WHEN** the engine stalls, which stops it without an ignition press
- **THEN** the engine tracks stop, including the idle loop

#### Scenario: The shut-down track is left to finish
- **WHEN** the engine is off and the shut-down track is still sounding
- **THEN** it is not cut short, so the engine's stop is heard in full

#### Scenario: Switching the engine back on
- **WHEN** the ignition action starts the engine again after a stop
- **THEN** the crank track plays from its start, as from any other start

### Requirement: The sounds do not change drivetrain behaviour

The sounds SHALL be presentation only.

#### Scenario: Starting the engine
- **WHEN** the ignition action is pressed on a stopped engine
- **THEN** the engine enters the running state on the same frame as before this change, with no new cranking state, RPM ramp or torque change

#### Scenario: Driving
- **WHEN** any engine track is playing
- **THEN** engine torque, wheel force, RPM, gear selection and the dashboard values are exactly as they would be without sound
