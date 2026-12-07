# Proposal: Player walking and vehicle enter/exit

## Why

The prototype is one car and one camera: there is no player outside the car, so the whole desert built around the highway can only ever be seen through a windscreen. Surviving on foot needs a body that walks, a camera that turns with the mouse, and a way in and out of the car that does not disturb any of the driving work already done.

The vehicle controller, drivetrain, audio and physics are working and stay as they are. This change adds a player beside them and one small gate in the car so it stops listening to the keyboard when nobody is in the seat.

## What changes

- **A `Player` body** (`scripts/player/player_controller.gd`, a `CharacterBody3D` with one capsule) walks with WASD at `4.5 m/s`, camera-relative, with gravity, and stands on the terrain's trimesh colliders, the highway box and the tracks. It is switched off rather than moved while the player drives.
- **A `PlayerCamera`** (`scripts/player/player_camera.gd`) orbits the player, turns with mouse motion, clamps its pitch and snaps to its orbit when it takes the viewport back.
- **A `DriverSeat` component** (`scripts/vehicle/driver_seat.gd`) holds the driver's position, the door position and the vehicle's controls gate. It resolves its own vehicle from its parent and finds that vehicle's chase camera among its children, so dropping a seat under any vehicle wires it. Seats register in a group.
- **A `VehicleInteraction` node** (`scripts/player/vehicle_interaction.gd`) finds the nearest free seat in range and offers "Press F to enter vehicle", enters on `interact` (F), and leaves on F again only below `2 km/h`, otherwise showing "Vehicle must be stationary". It owns the camera hand-over and the mouse capture, and it is the only node that knows about both the player and a vehicle. It holds **no vehicle of its own**: the target is whatever seat it was offered, and the vehicle and camera are asked for through that seat. It emits `seat_offered`, `seat_unoffered`, `vehicle_entered` and `vehicle_exited` with the specific seat, which is the pairing a later multiplayer layer has to replicate.
- **`carscript.gd` gains `controls_enabled`** and a setter. While false it zeros the driving inputs, holds the clutch and the brake, and ignores the ignition, shift and mode keys; the drivetrain, engine and audio keep running untouched, so the engine keeps its state when the player walks away.
- **`CameraFollowCar.gd`** gets an `active` flag and `set_active()`, snaps behind the car when it becomes current again, and follows its parent when no target is set. Its class is now `DrivingCamera`, so each vehicle can carry its own instance of it.
- **New input actions**: `interact` (F) and `walk_forward`, `walk_backward`, `walk_left`, `walk_right` (W/S/A/D).
- **`main.tscn`** gains the `Player`, `PlayerCamera`, `VehicleInteraction`, the car's `DriverSeat` and two bottom-centre prompt labels under the existing `Dashboard`.

## Impact

- New: `scripts/player/player_controller.gd`, `scripts/player/player_camera.gd`, `scripts/player/vehicle_interaction.gd`, `scripts/vehicle/driver_seat.gd`.
- Modified: `carscript.gd` (occupancy gate and one setter), `CameraFollowCar.gd` (class name, activation, parent target), `main.tscn` (four new nodes, the chase camera moved under the car, three sub-resources, four extras, two labels), `project.godot` (five actions).
- Unchanged: `scripts/vehicle/engine.gd`, `drivetrain.gd`, `clutch.gd`, `transmission.gd`, the audio scenes, `highway.gd` and everything under `scripts/world/`.

## Out of scope

- No character model, animation, IK or footsteps: the player is a capsule.
- No in-car driver model; the player body is hidden while seated.
- No inventory, stats, save system or interaction beyond vehicles.
- No second car placed in the world. The seat, the group lookup, the per-vehicle camera and the interaction code all support one, but only the existing car gets a seat in this change.
- No networking. The enter/exit signals and the player-to-seat pairing are the hooks a later multiplayer layer needs; nothing is replicated or acknowledged here.
- No exit push or ragdoll: the door position is probed downward once and the player is placed there.

## Risks

- **Nothing is parsed or playtested.** `godot` is not on `PATH` here, so the new scripts have never been compiled and no walk, enter or exit has been run. Every behavioural claim below is `needs manual playtest`.
- **The parked car is held by the clutch and brake**, not by a handbrake the game models. A car left in gear cannot creep away, but that also means stepping out always disengages the drivetrain; a player who wants to coast away from the door cannot.
- **The walking camera has no spring arm**, so a cliff or a wall between the player and the camera is not pushed out of the way.
- **The exit position is one fixed offset** on the driver's side. Exiting into a rock face, a guardrail or the median barrier is possible; the ground probe only prevents the player from being placed in mid-air.
- **One interaction node serves one player.** Camera, prompt and message are per-instance exports, so a second player needs its own instance of the node with its own references; the seat lookup itself is shared through the group.
