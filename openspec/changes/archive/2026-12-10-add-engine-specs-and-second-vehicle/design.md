# Design

## Context

See `proposal.md` - Why for motivation. What shapes the approach:

**Current state.** `main.tscn` holds one `Car`: a `RigidBody3D` with `carscript.gd`, a `Drivetrain` instance from `drivetrain.tscn` (itself `CarEngine`, `Clutch` and `Transmission` nodes), three audio nodes, a `DriverSeat`, a `DrivingCamera`, a collision shape and the sedan's `car_model` instance. Chassis values now live in `resources/vehicles/sedan.tres` (archived change `2026-12-10-add-modular-vehicle-config`), but the drivetrain's numbers are still exports on the nodes:

| Value | Where it was | Value |
|---|---|---|
| `max_engine_force` | `Drivetrain` node | 5400.0 N |
| `idle_rpm` / `redline_rpm` / `light_acceleration_rpm` | `CarEngine` | 900 / 6500 / 3200 |
| `rpm_response` / `rpm_fall_response` / `coupled_rpm_response` | `CarEngine` | 3 / 8 / 12 |
| `limiter_band_rpm` | `CarEngine` | 50.0 |
| `over_rev_braking_torque_per_rpm` / `engine_braking_torque_at_redline` | `CarEngine` | 0.05 / 80.0 |
| `throttle_support_rpm` / `stall_rpm` / `stall_duration` | `CarEngine` | 1500 / 900 / 0.25 |
| `gear_ratios` / `final_drive` | `Transmission` | `[-3.2, 0, 4.89, 2.93, 1.91, 1.42, 1.13, 0.96]` / 3.9 |
| shift rules (`threshold` / `time` / `reverse limit`) | `Transmission` | 0.15 / 0.25 / 1.0 |

Body, seat and camera are already per-vehicle by design: `DriverSeat` falls back to its parent as the vehicle and looks for a `DrivingCamera` among that parent's children, and `VehicleInteraction` finds seats through the `driver_seats` group. The Rancher already exists as `Models/Crawford_Rancher/Crawford_Rancher.tscn` (a `Node3D` with the OBJ mesh) and `resources/vehicles/rancher.tres`.

**Constraints from the request.** Archive the finished change, add engine specs, and put the Rancher in the level. Preserve the chassis resource work, the manual transmission and the engine behaviour.

**Verified before designing:** the only single-car assumptions in `carscript.gd` are `../Dashboard/...` (one set of labels for the level, so two cars would both write them) and `$car_model/FBX_Root/...` (sedan wheel paths). Nothing else in the controller, drivetrain or interaction code is keyed to a particular car.

## Goals / Non-Goals

**Goals:**

- An engine is a resource beside the chassis resource, applied to the same `drivetrain.tscn` instance.
- Two cars share one level, one controller script and one set of HUD labels, each with its own chassis, engine, seat and camera.

**Non-Goals (design level):**

- No third engine tune, no runtime engine swap, no per-vehicle HUD node, no `VehicleBody3D` migration.
- `wheel_radius` and `max_speed` stay on the `Drivetrain` node: they describe the vehicle's driveline, not the engine. So does clutch behaviour.
- No change to the transmission's shift policy or the engine's state machine; `apply_specs()` only writes the values those rules already read.

## Decisions

### D-1 `EngineSpecs` holds engine and gearbox, and nothing else

**Decision:** `EngineSpecs` carries `max_engine_force`, the engine speed limits, response rates, limiter and braking torques, stall rules, `gear_ratios`, `final_drive` and the shift rules. Chassis values stay in `VehicleStats`; `wheel_radius`, `max_speed` and the clutch stay on their nodes.

**Rationale:** `max_engine_force` is the engine's output - leaving it on the Drivetrain would mean swapping an engine could not make the car stronger - while `wheel_radius` is a property of the car's tyres and `max_speed` a cap on the vehicle. The split is what makes the archive's D-2 promise ("the engine swap is one `EngineSpecs` resource applied alongside `stats`") real without moving anything that belongs to the body.

### D-2 The drivetrain applies its own configuration

**Decision:** `Transmission.apply_specs()` and `CarEngine.apply_specs()` assign their own values, and `Drivetrain.apply_specs(specs)` calls both and takes `max_engine_force`. `carscript.gd` holds the per-vehicle `engine_specs` export and forwards it in `_ready()`.

**Rationale:** Each component owns the fields its rules read, so no outside code needs to know the field list, and the vehicle keeps one inspector slot per configuration file, exactly like `stats`. Applying from `_ready()` is late enough that every node exists and early enough to precede the first physics frame.

**Consequence:** the gearbox rebuilds its gear map in `apply_specs()` and lands in neutral, because the ratios it was holding no longer describe the gear it was in. `_ready()` already leaves it in neutral, so load behaviour is unchanged.

### D-3 A car without an engine resource still drives

**Decision:** `carscript.apply_engine_specs()` returns silently when `engine_specs` is empty, keeping the drivetrain's own node values; it warns only when specs exist but no `Drivetrain` is wired.

**Rationale:** The `Inline 6` file repeats the current values, so the fallback and the assigned path describe the same engine. A warning for a missing optional resource would be noise in every test scene; a missing drivetrain with specs assigned is a real wiring error.

### D-4 Wheel animation is optional, the HUD belongs to the occupied car

**Decision:** The two wheel nodes are looked up with `get_node_or_null` and both turns are null-guarded. The per-frame dashboard write is gated on `controls_enabled`, and `_ready()` writes the labels once so the panel starts populated.

**Rationale:** The Rancher mesh has no `FBX_Root` wheel hierarchy, and erroring per frame because a model carries no wheel nodes would make a cosmetic detail fatal. The labels are one set for the level, so a parked car writing them would overwrite the readout of the car being driven; the single write at load keeps the panel reading `0 / N / 0` while the player is on foot, and both cars produce identical values at rest.

**Trade-off:** while the player is on foot, the panel now keeps the last values of the car they left instead of continuing to follow an idling engine. With two cars, "which engine should the panel follow" has no single answer; the occupied car is the one the player is looking at.

### D-5 The Rancher is assembled in `main.tscn`, not by changing `drivetrain.tscn`

**Decision:** the `Rancher` node carries its own body, `rancher.tres`, `inline_6.tres`, model, box collider, `Drivetrain` instance, audio nodes, `DriverSeat` and `DrivingCamera`. `drivetrain.tscn` is untouched.

**Rationale:** assigning specs at the car keeps one engine file per vehicle without making the shared drivetrain scene editable per instance, and the nodes it needs (seat, camera) are already findable through the group and parent lookups.

**Model orientation:** the OBJ is 7.34 m along X and 2.78 m along Z with its wheel bottoms at `y = -1.27`, so the instance is rotated 90° about Y to put its long axis on the car's forward axis (-Z) and lifted 1.27 m so the wheels touch the car's origin. Which end is the nose cannot be established from the mesh data; if it is wrong the fix is the sign of that rotation. The collider is a `BoxShape3D` of 2.8 x 2.0 x 7.4 m at `y = 1.0`, matching the rotated mesh.

## Measurements

Headless harness (temporary, deleted after the change): instanced `main.tscn`, printed both cars' applied configuration, then drove the Rancher from rest through `Input` (clutch in, ignition, 1st gear, clutch out, throttle) for 4 s.

| Check | Sedan | Rancher |
|---|---|---|
| Applied mass | 1200 kg | 2600 kg |
| Applied engine redline / ratios / force | 6500 RPM / 8 entries / 5400 N | 6500 RPM / 8 entries / 5400 N |
| Speed after 2 s of full throttle in 1st | 18.5 km/h (archived change, sedan body) | 7.8 km/h |
| Speed after 4 s | 22.1 km/h (archived change) | 16.2 km/h |
| Parked car while the other is driven | 0.00 km/h, gear N | 0.00 km/h, gear N |
| Wheel nodes resolved | both | none (model has no wheels) |
| Seats in the level | 2 | 2 |
| Dashboard at load, before anyone enters | `RPM: 0`, `GEAR: N` | same labels |

Interpretation:

- Both cars report the same engine, which is what sharing `inline_6.tres` means: the drivetrain is unchanged and only the chassis separates them.
- The Rancher's 2 s and 4 s figures sit in the same band as the archived change's 7.2 / 15.5 km/h for the rancher chassis, which were measured by swapping `stats` onto the sedan body. The bodies differ (box 2.8 x 2.0 x 7.4 m here, the sedan's 4 x 10.4 m box before) and the runs are not a like-for-like pair; the in-level number is the one that describes the Rancher.
- The parked car staying at 0.00 km/h in neutral while the Rancher drives is the input isolation: `DriverSeat` parks a car with no occupant, and both cars start parked.
- The panel ignoring the parked car and following the driven one is visible in the same run (`RPM: 2294` from the Rancher, not `0` from the sedan).

## Sanity checks

- The sedan's scene values are unchanged apart from the added `engine_specs` line, and both cars apply the same engine file, so the sedan's engine feel is the current one.
- `inline_6.tres` repeats the node defaults value for value, so applying it changes nothing about the sedan's drivetrain.
- The gearbox is in neutral at load with both cars, and a 1st-gear launch reached 1499 RPM without stalling, so the engine state machine and stall rules still work through the resource.
- Anything about how the Rancher looks in the level, how it drives and how the two cars feel next to each other needs a manual playtest.
