# Tasks

Every step leaves the project loadable and drivable. The engine resource repeats the drivetrain's current values exactly, so the sedan's drivetrain is never in flight.

Headless load check used throughout (Godot 4.7.2; the binary here is `Godot_v4.7.2-stable_win64_console.exe`):
`"$GODOT" --headless --editor --quit --path .` - passes only if the exit status is 0 and the log has no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines.

## 1. Inspect before changing anything

- [x] 1.1 Re-read `carscript.gd`, `scripts/vehicle/drivetrain.tscn`, `engine.gd`, `transmission.gd`, `clutch.gd`, `driver_seat.gd`, `vehicle_interaction.gd`, `CameraFollowCar.gd` and `main.tscn`, and record the baseline: the engine and gearbox values are exports on the nodes, while the body, camera and seat are already per-vehicle.
- [x] 1.2 Confirm what blocks a second car: `carscript.gd` reads `../Dashboard/...` (one set of labels for the level) and `$car_model/FBX_Root/...` (sedan-specific wheel paths), and `D-6` of the archived change deferred the second car for exactly that reason.

## 2. The engine resource

- [x] 2.1 Add `scripts/vehicle/engine_specs.gd`, `class_name EngineSpecs extends Resource`, with `max_engine_force`, `idle_rpm`, `redline_rpm`, `light_acceleration_rpm`, the three response rates, `limiter_band_rpm`, the two braking torques, the stall rules, `gear_ratios`, `final_drive` and the three shift rules. No chassis value in the file.
- [x] 2.2 Add `resources/engines/inline_6.tres` repeating the current engine and gearbox values, and verify it loads as `EngineSpecs` with the expected redline and ratio count.

## 3. The drivetrain applies its configuration

- [x] 3.1 `CarEngine.apply_specs(specs)` assigns the twelve engine values; `Transmission.apply_specs(specs)` assigns the gearbox values, rebuilds the gear map and lands in neutral; `Drivetrain.apply_specs(specs)` calls both and takes `max_engine_force`. No state machine, force formula or shift rule changes.
- [x] 3.2 `carscript.gd` gains `engine_specs: EngineSpecs` and `apply_engine_specs()` called from `_ready()`, with a warning when specs are assigned but no drivetrain is wired and a silent early return when specs are empty.

## 4. The second car

- [x] 4.1 Make the controller tolerant of a model without wheels: look the two wheel nodes up with `get_node_or_null` and guard the rotation.
- [x] 4.2 Gate the dashboard write on `controls_enabled`, because every vehicle shares the level's labels and only the occupied car may write them.
- [x] 4.3 Add the `Rancher` subtree to `main.tscn`: body with `rancher.tres` and `inline_6.tres`, the Crawford Rancher model rotated onto the car's forward axis, a `BoxShape3D` collider sized to the mesh, its own `Drivetrain`, audio nodes, `DriverSeat` and `DrivingCamera`. Assign `engine_specs` to the existing `Car` too.
- [x] 4.4 Confirm the sedan's node values are untouched, so the existing car drives exactly as before (`main.tscn` diff is additions plus one `engine_specs` line).

## 5. Verify headlessly

- [x] 5.1 Headless editor scan: exit 0, no `SCRIPT ERROR`, `Parse Error` or `Invalid` lines, and `EngineSpecs` in `.godot/global_script_class_cache.cfg`.
- [x] 5.2 Load `main.tscn` headlessly and confirm both bodies report their configured mass, both drivetrains report the resource's redline and ratio count, and neither car is in gear at rest.
- [x] 5.3 Drive the Rancher headlessly through `Input` (clutch, ignition, 1st gear, throttle) and record its speed, confirming it moves with the rancher's mass and the shared engine.
- [x] 5.4 Confirm the second car is reachable: the seat group contains two seats, each resolving its own vehicle and chase camera.

## 6. Manual playtest - needs manual playtest

The agent cannot drive the car, and cannot judge how the Rancher's model sits in the world.

1. Load `main.tscn`: the Rancher must stand behind the sedan on the road, sitting on its wheels, facing the same way.
2. Walk to it, press F: the camera must switch to the Rancher's chase camera and the dashboard must show its telemetry.
3. Drive it: it must feel markedly heavier than the sedan - slower to pull away, longer to stop, wider to turn - and it must shift, idle, stall and creep exactly like the sedan.
4. Enter and leave both cars: the HUD must follow the car being driven, and the parked car must never answer the keys.
5. Flip the Rancher model's yaw in `main.tscn` if its nose points the wrong way along the road.
