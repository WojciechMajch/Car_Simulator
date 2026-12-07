# player/on-foot-movement Specification

## Purpose

Defines the player body that walks the map outside a vehicle: the movement, the way it follows the walking camera, and the state it takes while the player is driving instead.

## Requirements

### Requirement: The player walks on the world's surfaces

The player SHALL be a `CharacterBody3D` with one capsule collider, SHALL move at `walk_speed` (`4.5 m/s`) with acceleration toward the target velocity, SHALL fall under the project's gravity, and SHALL stand on the terrain, the highway and the tracks through the collision that already exists.

#### Scenario: Walking off the road
- **WHEN** the player leaves the flat corridor and walks onto the desert
- **THEN** the body follows the ground up and down without falling through it or stepping into it

#### Scenario: A cliff
- **WHEN** the player walks into a mesa cliff
- **THEN** the body is stopped by the slope instead of climbing it

### Requirement: Movement follows the walking camera

The walking direction SHALL be taken from the walking camera's heading, flattened onto the ground plane, so the input keys always move the player relative to wherever the camera looks.

#### Scenario: Turning the camera
- **WHEN** the player turns the camera and presses W
- **THEN** the player walks away from the camera in the new direction

#### Scenario: Looking down
- **WHEN** the camera is pitched up or down
- **THEN** walking speed and direction on the ground are unchanged

### Requirement: The walking camera orbits the player

The walking camera SHALL orbit its target at an exported distance and pivot height, SHALL turn with mouse motion while the mouse is captured, SHALL clamp its pitch, and SHALL snap to its orbit when it becomes the current camera again.

#### Scenario: Mouse look
- **WHEN** the player moves the mouse while on foot
- **THEN** the view turns around the player and stops at the pitch limits instead of flipping over

#### Scenario: Coming back from driving
- **WHEN** the player leaves the car and the walking camera becomes current
- **THEN** it is already in its orbit position instead of flying in from the car

### Requirement: Walking is switched off while seated

While the player sits in a vehicle, the player SHALL have no visible body, no active collider, no physics processing and no response to walking input, and SHALL be placed at the seat.

#### Scenario: Sitting in the car
- **WHEN** the player is inside a vehicle and presses W
- **THEN** the car drives and the hidden player body does not move or push against it

#### Scenario: Leaving the car
- **WHEN** the player exits the vehicle
- **THEN** the body is visible and collidable again at the door, and walking input is back
