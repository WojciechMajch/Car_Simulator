# Tasks

Every step leaves the scene loadable. The player, its camera and the prompt exist before the interaction code looks for them, and the car only loses its inputs after the seat can give them back.

**Note for this environment:** `godot` is not on `PATH` here, so nothing was parsed, rendered, walked or driven. Every behavioural item is `needs manual playtest`.

## 1. Inspect what exists

- [x] 1.1 Confirm the vehicle controller is one script reading input in `_physics_process` and applying force in `_apply_drivetrain_force()`: `carscript.gd` reads `accelerate`, `reverse`, `clutch`, `brake`, `steer_left`, `steer_right`, `engine_start_stop`, `shift_up`, `shift_down` and `toggle_acceleration_mode` directly.
- [x] 1.2 Confirm the only camera is `Camera3D` with `CameraFollowCar.gd`, targeting `../Car`, with no activation switch.
- [x] 1.3 Confirm there is no player, no mouse capture and no interact action in `project.godot`.
- [x] 1.4 Confirm the car sits on the highway at `(7.4, 0, 0)` with its box half-width 1 m and the guardrail at `x = ±15.3`, so the player can spawn and step out beside it without landing in a rail.

## 2. Add the player

- [x] 2.1 `scripts/player/player_controller.gd` (`class_name PlayerController`, `CharacterBody3D`) walks with `walk_forward`/`walk_backward`/`walk_left`/`walk_right` at `walk_speed` (`4.5`), blends toward the target velocity with `acceleration`, applies `get_gravity()` and calls `move_and_slide()`. Verify `grep -n "move_and_slide\|get_gravity\|walk_forward" scripts/player/player_controller.gd`.
- [x] 2.2 Movement is camera-relative: the input vector is applied to the camera's flattened forward and right axes, so the camera's pitch cannot change the walking direction. Verify `_get_camera_relative_direction()`.
- [x] 2.3 `set_active(false)` hides the body, stops its physics, zeroes its velocity and disables its collision shape deferred; `teleport_to()` repositions it. Verify `grep -n "func set_active\|func teleport_to\|set_deferred" scripts/player/player_controller.gd`.
- [x] 2.4 `scripts/player/player_camera.gd` (`class_name PlayerCamera`) orbits its `target` with yaw and clamped pitch from `InputEventMouseMotion` while the mouse is captured, and lerps to the orbit position. Verify `grep -n "InputEventMouseMotion\|make_current\|_snap" scripts/player/player_camera.gd`.

## 3. Add the seat and the interaction

- [x] 3.1 `scripts/vehicle/driver_seat.gd` (`class_name DriverSeat`, `Marker3D`) joins `GROUP` in `_ready`, resolves its vehicle from its parent when the export is empty, finds the vehicle's `DrivingCamera` among its children, parks the vehicle with `set_occupied(false)` so a car that starts in the scene does not answer keys before the player has ever entered, and exposes `get_vehicle()`, `get_driving_camera()`, `get_speed_kmh()`, `get_exit_position()` and `set_occupied()`. Verify `grep -n "const GROUP\|func get_vehicle\|func get_driving_camera\|func get_speed_kmh\|func get_exit_position\|func set_occupied" scripts/vehicle/driver_seat.gd`.
- [x] 3.7 The interaction node holds no vehicle and no shared driving camera: `_occupied_seat` is cleared on exit, `_find_ground()` and the camera come from the seat, and `get_occupied_seat()` / `get_occupied_vehicle()` expose the current one. Verify `grep -n "driving_camera\|_occupied_seat\|get_occupied" scripts/player/vehicle_interaction.gd` and that no `@export` names a vehicle or a camera of the scene.
- [x] 3.2 `scripts/player/vehicle_interaction.gd` (`class_name VehicleInteraction`) finds the nearest free seat in `DriverSeat.GROUP` within `interaction_range` in `_process` and shows `enter_prompt`. Verify `grep -n "DriverSeat.GROUP\|interaction_range\|enter_prompt" scripts/player/vehicle_interaction.gd`.
- [x] 3.3 `interact` enters the nearest seat: the seat is marked occupied, the player is hidden and moved to it, and the driving camera takes over. Verify `_enter()`.
- [x] 3.4 `interact` exits only at or below `max_exit_speed_kmh` (`2.0`); above it, `moving_message` is shown for `message_duration` and nothing else changes. Verify `_try_exit()` checks the speed before any state change.
- [x] 3.5 The exit position is the seat's `exit_offset` in world space, probed downward with a ray that excludes the player and the vehicle, and lifted by `ground_clearance`. Verify `_find_ground()`.
- [x] 3.6 The interaction node fails loudly when a reference is missing instead of dereferencing null every frame. Verify `_has_references()` is called first in `_ready()`.

## 4. Gate the vehicle and the cameras

- [x] 4.1 `carscript.gd` gains `@export var controls_enabled` and `set_controls_enabled()`. Verify `grep -n "controls_enabled\|func set_controls_enabled" carscript.gd`.
- [x] 4.2 While unoccupied, the car zeroes throttle and reverse, forces clutch and brake to `1.0` and ignores the ignition, mode and shift keys, while `drivetrain.update()`, the engine, the audio and the dashboard keep running. Verify `grep -n "if not controls_enabled" carscript.gd` and that `drivetrain.update(` is outside that block.
- [x] 4.3 `_apply_steering()` passes a zero axis while unoccupied. Verify `grep -n "if controls_enabled" carscript.gd`.
- [x] 4.4 `CameraFollowCar.gd` gains `class_name DrivingCamera`, an `active` flag, `set_active()`, a snap on activation and a parent fallback for `target`, so a vehicle can carry its own camera. Verify `grep -n "class_name DrivingCamera\|func set_active\|func _ready\|_snap" CameraFollowCar.gd`.
- [x] 4.6 The chase camera is a child of the car (`Car/DrivingCamera`), not a scene-level camera pointed at `../Car`, so nothing outside the vehicle names it. Verify `grep -n "DrivingCamera" main.tscn` finds it under `Car` and `grep -n "Camera3D\" parent=\".\"" main.tscn` finds nothing.
- [x] 4.5 The engine state is never written by the seat or the interaction code: neither script calls `toggle_engine()` or touches `drivetrain`. Verify `grep -n "toggle_engine\|drivetrain" scripts/player/vehicle_interaction.gd scripts/vehicle/driver_seat.gd` returns nothing.

## 5. Input and scene wiring

- [x] 5.1 `project.godot` gains `interact` (F) and `walk_forward`, `walk_backward`, `walk_left`, `walk_right` in the existing format, with no other action changed. Verify `git diff project.godot` shows only the five added blocks.
- [x] 5.2 `main.tscn` gains `Player` (with `Body` and `CollisionShape3D`), `PlayerCamera`, `VehicleInteraction`, `Car/DriverSeat`, `Car/DrivingCamera` and the two bottom-centre labels, with four new `ext_resource` entries and three sub-resources. Verify `grep -n "Player\|DriverSeat\|DrivingCamera\|VehicleInteraction\|1_ply\|1_pcam\|1_vint\|1_seat" main.tscn`.
- [x] 5.3 Every `NodePath` in the new nodes resolves and every `node_paths` entry is an exported property of that node's script. Checked with a script over the scene and the scripts.
- [x] 5.4 Every `res://` path in `main.tscn` exists and no `unique_id` is duplicated. Checked with a script over the scene file.
- [x] 5.5 Every input action used in code exists in `project.godot`. Checked with a script over the scripts and `project.godot`.
- [x] 5.6 `project.godot` gains `quit_game` (Escape) and `scripts/system/quit_handler.gd` (`class_name QuitHandler`) quits the tree on it, and `main.tscn` gains a `QuitHandler` node. Verify `grep -n "quit_game" project.godot` and `grep -n "QuitHandler\|1_quit" main.tscn`.

## 6. Verification

- [x] 6.1 The three new scripts and the edited `CameraFollowCar.gd` are tab-indented, with balanced brackets. Checked with a script; no Godot parser available.
- [x] 6.2 The new scripts are typed: every member, parameter and return value has a type. Re-read by hand.
- [ ] 6.3 Headless load: `godot --headless --quit --path .` exits `0` with no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines. Not run: `godot` is not on `PATH` here.
- [ ] 6.4 Playtest. Not run: needs a display.

### Needs manual playtest

1. Launch: the camera looks at the player, the mouse is captured, and the car is exactly where it spawns today.
2. Walk with WASD: speed feels like `4.5 m/s`, the body turns to face travel, and the camera follows without obvious lag.
3. Walk over the verge onto the terrain and up a slope; confirm the player stands on it and cannot walk up a cliff face.
4. Walk the 4–5 m to the car; confirm "Press F to enter vehicle" appears at `interaction_range` and disappears when walking away.
5. Press F: the player disappears, the driving camera snaps behind the car, and W/A/S/D drive the car exactly as before this change.
6. Start the engine (I) inside the car, then drive and stop. Press F below 2 km/h: the player appears beside the driver's door on the ground, not inside the car, and the walking camera takes over.
7. Drive above 2 km/h and press F: the exit is refused, "Vehicle must be stationary" appears, and the car keeps responding to the keys.
8. With the engine running, exit and listen: it keeps idling, the dashboard keeps updating, and pressing I outside the car does nothing.
9. Walk away and back; press F again: the same car is entered, and its engine state is whatever it was left as.
10. Exit with the engine off, walk away, return and enter: the engine is still off and I still starts it.
11. While outside the car, hold W/A/S/D and Space: the car must not move, rev, shift or start.
12. Walk onto a slope or a track, exit there, and check the player lands on the surface; also try exiting next to the median barrier and the guardrail to see the known exit-position limitation.
13. Check that only one camera is ever active (no flicker or doubling) across several enter/exit cycles, and that no physics warning appears in the console.
14. With a second car and seat added as a test, walk between them and confirm the prompt follows the nearest one, entering each gives its own camera, and the first car stays parked where it was left.
15. Press Escape on foot and again while driving: the window closes both times.
