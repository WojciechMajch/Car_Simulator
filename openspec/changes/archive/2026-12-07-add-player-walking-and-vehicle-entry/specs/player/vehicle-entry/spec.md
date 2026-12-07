# player/vehicle-entry Specification

## Purpose

Defines how the player gets into and out of a vehicle: the proximity offer, the `interact` key, the hand-over of body and camera, the stationary rule for leaving, and how a second vehicle would take part.

## Requirements

### Requirement: A free vehicle in range is offered

The interaction node SHALL look for the nearest unoccupied driver's seat within `interaction_range` (`3.5 m`) of the player each frame and SHALL show `enter_prompt` ("Press F to enter vehicle") only while one is found.

#### Scenario: Walking up to the car
- **WHEN** the player walks within `3.5 m` of the car's driver's seat while on foot
- **THEN** the prompt appears at the bottom of the screen

#### Scenario: Walking away
- **WHEN** the player moves out of range, or is already sitting in the vehicle
- **THEN** the prompt is hidden

### Requirement: The interact key enters the vehicle

Pressing `interact` (F) near an offered seat SHALL mark the seat occupied, hide and disable the player body, activate the chase camera that belongs to that vehicle, release the mouse, and enable the vehicle's driving controls.

#### Scenario: Entering
- **WHEN** the player presses F while the prompt is showing
- **THEN** the player is in the driver's seat, the driving camera is the only active camera, and W/A/S/D drive the car as they did before this change

#### Scenario: Driving after entering
- **WHEN** the player drives immediately after entering
- **THEN** acceleration, braking, steering, shifting, the ignition, the audio and the dashboard behave exactly as they do without this feature

### Requirement: Leaving needs a stationary vehicle

Pressing `interact` while seated SHALL read the vehicle's road speed and SHALL refuse the exit above `max_exit_speed_kmh` (`2.0 km/h`), leaving the player seated and showing `moving_message` ("Vehicle must be stationary") for `message_duration`. Below the limit the exit SHALL happen.

#### Scenario: Rolling to a stop
- **WHEN** the player presses F while the car is rolling faster than `2 km/h`
- **THEN** the player stays in the car, the message appears, and control of the car is unchanged

#### Scenario: Parked
- **WHEN** the player presses F at or below `2 km/h`
- **THEN** the player leaves the car

### Requirement: Leaving places the player beside the driver's door

On a permitted exit the player SHALL be placed at the seat's `exit_offset` in world space, projected down onto the ground with the vehicle and the player excluded from the probe, SHALL be made visible and collidable again, and SHALL get the walking camera and the mouse capture back. The vehicle's driving controls SHALL be released.

#### Scenario: Stepping out
- **WHEN** the player exits on the road, a track or the desert
- **THEN** the player stands on that surface beside the driver's door with the walking camera active, and WASD walks

#### Scenario: The car afterwards
- **WHEN** the player has left
- **THEN** the car no longer reacts to any driving key

### Requirement: Any vehicle with a seat takes part

Seats SHALL be discovered through a group, and the interaction node SHALL use only the seat's own methods. A seat SHALL resolve the vehicle it belongs to and that vehicle's chase camera itself, so an additional vehicle needs its own seat node and its own camera and nothing else.

#### Scenario: A second vehicle
- **WHEN** a second vehicle with a `DriverSeat` and a `DrivingCamera` is placed in the scene
- **THEN** approaching, entering and leaving it works the same way, with the correct camera, without editing the interaction code or pointing it at the new car

#### Scenario: A vehicle without a camera
- **WHEN** a vehicle has a seat but no chase camera
- **THEN** entering it still works and the walking camera's last frame stays up instead of erroring

### Requirement: The interaction acts on one specific vehicle at a time

The interaction node SHALL NOT hold a permanent reference to any vehicle. It SHALL keep the seat it is currently in, clear it on exit, and name that specific seat in its offer, enter and exit signals, so a listener can identify which vehicle was involved.

#### Scenario: Asking what the player is in
- **WHEN** another system asks the interaction node which vehicle the player occupies
- **THEN** it gets the vehicle through the current seat, or nothing while the player is on foot

#### Scenario: A record of the transition
- **WHEN** the player enters or leaves a vehicle
- **THEN** a signal fires once with that vehicle's seat, which is the pairing a multiplayer layer would replicate
