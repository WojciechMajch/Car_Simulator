# Design: Player walking and vehicle enter/exit

## D-1 The player is a plain `CharacterBody3D`

`PlayerController` extends `CharacterBody3D` with one `CapsuleShape3D` (0.35 m radius, 1.8 m tall, origin at the feet). Godot's `move_and_slide()` already slides along the terrain trimesh, the highway ground box, the walls and the car's box, and gravity comes from `get_gravity()`, so no custom ground sampling or terrain height lookup is needed. Slope limits come from the default 45° floor angle, which is what stops the player walking up a mesa cliff.

This keeps the player independent of the terrain generator: it reads no `DesertTerrain` API and works on the corridor, the tracks and the desert alike.

## D-2 Walking has its own input actions

`walk_forward`/`walk_backward`/`walk_left`/`walk_right` are new actions on the same physical keys as `accelerate`/`reverse`/`steer_left`/`steer_right`. Reusing the driving actions would have made `PlayerController` read a variable called `accelerate`, and would have coupled walking to a later rebind of the driving scheme.

Both consumers are gated, so the duplicate bindings never act at the same time: the player ignores input while seated, and the car ignores input while unoccupied. The new actions copy the existing bindings' format, including the `device` value the driving keys already use, so walking matches whatever the driving keys do on this machine.

## D-3 The car gets one gate, not a new controller

`carscript.gd` reads its input in `_physics_process` and passes numbers to the drivetrain. The change adds `controls_enabled` and a `set_controls_enabled()` setter, and while it is false:

- `accelerate_input`, `reverse_input` are zeroed,
- `clutch_input` and `brake_input` are forced to `1.0`,
- the ignition, acceleration-mode and shift keys are not read,
- `_apply_steering()` passes a zero axis.

Everything else - `drivetrain.update()`, the engine, the stall and idle logic, the audio lanes, the dashboard - runs exactly as before. There is no second controller and no rewrite, so the driving behaviour inside the car is bit-for-bit the old one.

## D-4 A parked car holds its ground

With the engine running in 1st left in gear, the drivetrain's idle creep would push the car away from the door. Rather than add a handbrake system, the seat releases the clutch and applies the brake while the car is unoccupied: creep cannot develop, and the brake stops whatever the slope does. The engine keeps idling, which is what requirement 3 asks for, and the clutch/brake values are the same numbers the player's own keys produce.

The trade-off is that stepping out always disconnects the drivetrain; a car left idling in gear is held rather than rolling. This is documented in the proposal's risks.

## D-5 The vehicle side is a seat component, not a hard-coded car

`DriverSeat` is a `Marker3D` child of the vehicle holding the local seat position and the local door offset (`exit_offset`). It resolves its vehicle from its parent when the export is empty, finds that vehicle's `DrivingCamera` among its children, registers in `driver_seats`, exposes `get_vehicle()`, `get_driving_camera()`, `get_speed_kmh()`, `get_exit_position()` and `set_occupied()`, and forwards occupancy to the vehicle's `set_controls_enabled()` if it has one.

`VehicleInteraction` only ever iterates that group and calls those methods, and it stores the *seat*, never a vehicle: `_occupied_seat` is the one it entered and is cleared on exit, and the ray exclusion and the camera both come from `seat.get_vehicle()` and `seat.get_driving_camera()`. A second vehicle therefore needs a seat node under it and nothing else; the interaction code never mentions the car's script, node path or class. The seat also parks its vehicle on `_ready`, which is how the car in the scene starts with its controls off.

## D-6 One coordinator owns the camera hand-over, each vehicle owns its camera

There is no shared driving camera. The chase camera is a child of the vehicle (`Car/DrivingCamera`), and `DrivingCamera` follows its parent when no target is exported, so a vehicle scene carries its own camera and nothing outside has to point at it. `VehicleInteraction` therefore exports only the player, the walking camera and the two labels; it asks the seat for the vehicle's camera when it needs it.

`VehicleInteraction` is still the single node that calls `player.set_active()`, `walking_camera.set_active()`, the seat's camera `set_active()` and `Input.set_mouse_mode()`, so there is no path where both cameras are current or both bodies are live.

Both cameras only *take* the viewport on activation (`make_current()`); deactivation just stops their tracking. The activating camera is therefore made current before the other one stops, and the viewport is never left without a camera for a frame. Activation also sets a snap flag so the camera lands in its correct place instead of sweeping across the map from where it was parked. A vehicle without a chase camera simply leaves the walking camera's last frame up while the player drives.

## D-7 The exit speed check reads the body once

`DriverSeat.get_speed_kmh()` returns `linear_velocity.length() * 3.6`, the same expression the dashboard's speed label uses, so the number in the HUD and the number the exit check compares against agree. The limit is `max_exit_speed_kmh` (default 2.0) and lives on the interaction node, not on the car.

The check runs before anything else in the exit path, so a refused exit leaves the seat occupied, the cameras as they were and the player still hidden. The magnitude includes any vertical motion, which is intentional: a car that is falling or bouncing is not stationary either.

## D-8 Leaving places the player on the ground beside the door

`DriverSeat.get_exit_position()` transforms `exit_offset` (default `(-2.0, 2.2, -0.4)`, vehicle-local: a metre outside the driver's door) into world space. `VehicleInteraction` then casts one ray straight down from `ground_probe_height` above it, excluding the player's and the car's `RID`, so it lands on the terrain, the highway or a track rather than on the car. The hit is lifted by `ground_clearance` and the player is teleported there with the capsule's collision re-enabled afterwards, deferred, so the teleport cannot be resolved as a collision.

The probe does not test whether the chosen side is free: exiting into a cliff, a guardrail or the median barrier is still possible, and is listed as a known limitation.

## D-9 The seated player is hidden, not destroyed

Instead of removing the player from the tree, `PlayerController.set_active(false)` hides the body, stops its `_physics_process` and disables its collision shape deferred. Re-entry is then a state change, not a scene operation, and the player node keeps its identity for later systems. The body is teleported to the seat position so any future camera or HUD that reads its transform sees it in the driver's seat.

## D-10 Camera classes for typing

`CameraFollowCar.gd` gains `class_name DrivingCamera` so `VehicleInteraction` can type its `driving_camera` export instead of calling through an untyped `Node`. The script path and its uid are unchanged, so the scene keeps pointing at the same file.

## D-10 Addressing the specific vehicle, and the multiplayer shape

The interaction code names one vehicle at a time and never a fixed one:

- the offered target is the nearest unoccupied seat in `driver_seats`, recomputed every frame;
- entering stores that seat in `_occupied_seat` and clears it on exit, so no vehicle outlives an interaction;
- `get_occupied_seat()` and `get_occupied_vehicle()` let the HUD or a later system ask which vehicle the player is in without the interaction exposing a stored car;
- `seat_offered`, `seat_unoffered`, `vehicle_entered` and `vehicle_exited` all carry the `DriverSeat`, so a listener can identify the vehicle (`seat.get_vehicle()`) without any global "the car" assumption.

That signal pair is the whole multiplayer hook: a network layer replicates `vehicle_entered(player, seat)` and `vehicle_exited(player, seat)`, and every player node instance keeps its own interaction node, walking camera and labels. Nothing here implements replication, authority or prediction; the point is that no code would have to be restructured to add it.

## Verification limits

There is no Godot binary on `PATH` in this environment. The scripts have not been parsed, the scene has not been loaded and nothing has been driven or walked. Static checks cover input-action names, `ext_resource` paths, node paths, unique ids and bracket/indent consistency only; every behaviour here is `needs manual playtest`.
