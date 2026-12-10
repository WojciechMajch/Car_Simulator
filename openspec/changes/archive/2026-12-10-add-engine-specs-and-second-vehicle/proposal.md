# Proposal

## Why

The chassis is data now, but the drivetrain still is not. Every number an engine and its gearbox produce - idle, redline, the rev response rates, the limiter band, over-rev and engine braking, the stall rules, the gear ratios, the final drive and the shift thresholds - is an `@export` on `CarEngine` or `Transmission` in `drivetrain.tscn`. With one car in the level that went unnoticed; a second vehicle in the level exposes it twice:

- A vehicle cannot carry its own engine. The only way to give the Rancher a different engine is to edit the shared `drivetrain.tscn`, which changes the sedan too.
- The level cannot hold a second car at all as it stands. `carscript.gd` reaches for `../Dashboard/...` and `$car_model/FBX_Root/...`, so two cars would both write the same HUD labels and any car whose model has no `FBX_Root` would fail.

The Rancher is already in the project as a model and a `VehicleStats` resource, so the remaining work is the engine resource and the level assembly.

## What Changes

- **An engine resource exists.** `scripts/vehicle/engine_specs.gd` defines `EngineSpecs extends Resource`: `max_engine_force`, engine speed limits, response rates, limiter and braking torque, stall rules, `gear_ratios`, `final_drive` and the shift rules. `resources/engines/inline_6.tres` reproduces today's engine and gearbox value for value.
- **The drivetrain applies it.** `Drivetrain.apply_specs(specs)` hands the engine values to `CarEngine.apply_specs()`, the gearbox values to `Transmission.apply_specs()` (which rebuilds the gear map from the new ratios and lands in neutral), and takes `max_engine_force` itself. `carscript.gd` gains an `engine_specs` export and forwards it in `_ready()`, so a vehicle's engine is a file assigned beside its chassis.
- **A second car is in the level.** `main.tscn` gains a `Rancher` node: its own body, `rancher.tres`, `inline_6.tres`, the Crawford Rancher model, a box collider, its own `Drivetrain` and audio nodes, its own `DriverSeat` and its own chase camera. Body, camera and seat are already per-vehicle by design, so entering it needs no new code.
- **The shared HUD belongs to the occupied car.** The dashboard labels are one set for the whole level, so the car only writes them while the player is sitting in it.
- **Wheel animation is optional.** The wheel nodes are looked up with `get_node_or_null`, so a model without them (the Rancher mesh) drives without error.

### Not in this change

No third engine or gearbox tune, no engine swap at runtime, no drivetrain force retune for the Rancher, no `EngineSpecs` for the clutch or `wheel_radius` / `max_speed` (they stay on the Drivetrain node), no per-vehicle HUD, no change to the transmission's shift policy or the engine's state machine.

## Impact

- **`carscript.gd` (shared script - needs team coordination).** One `engine_specs` export, `apply_engine_specs()` called from `_ready()`, optional wheel lookups with null guards, and the dashboard write gated on `controls_enabled`. No force formula, input read or drivetrain call changes.
- **`scripts/vehicle/engine.gd`, `transmission.gd`, `drivetrain.gd` (shared drivetrain scripts).** Each gains `apply_specs()`. The state machines, force calculations and shift rules are untouched; `apply_specs()` only assigns the values those rules read.
- **`main.tscn`.** One `Rancher` subtree, three `ext_resource` lines, one `BoxShape3D` and `engine_specs` on the existing `Car`. The sedan's node values are unchanged, so it drives exactly as before.
- **New files.** `scripts/vehicle/engine_specs.gd`, `resources/engines/inline_6.tres`.
- **Preserved behaviour.** The sedan and the Rancher both read `inline_6.tres`, which repeats the drivetrain's current values, so engine feel, per-gear top speeds, shifting, stalling, creep and engine braking are unchanged.
