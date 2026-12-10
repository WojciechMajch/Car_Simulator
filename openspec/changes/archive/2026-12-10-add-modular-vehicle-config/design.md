# Design

## Context

See `proposal.md` - Why for motivation. What shapes the approach:

**Current state.** `Car` in `main.tscn` is one `RigidBody3D` with `carscript.gd`, and it holds every chassis number as an export:

| Value | Where it was | Value |
|---|---|---|
| mass | `main.tscn`, `Car.mass` | 1200 kg |
| `steering_force` | `carscript.gd` | 20000.0 N*m per rad/s |
| `steering_max_yaw_rate` | `carscript.gd` | 1.2 rad/s |
| `steering_full_yaw_speed` | `carscript.gd` | 6.0 m/s |
| `lateral_grip` | `carscript.gd` | 3.0 1/s |
| `brake_force` | `carscript.gd` | 9000.0 N |
| `rolling_resistance_coefficient` | `carscript.gd` | 0.015 |
| `drag_coefficient` | `carscript.gd` | 0.30 |
| `frontal_area` | `carscript.gd` | 1.5 m² |
| `rolling_epsilon` | `carscript.gd` | 0.1 m/s |

The drivetrain is already split into `Engine`, `Clutch` and `Transmission` nodes under `drivetrain.tscn`, each with its own exports (`idle_rpm`, `redline_rpm`, `gear_ratios`, `final_drive`, shift rules, ...). `Drivetrain` itself carries the driveline numbers (`max_engine_force`, `wheel_radius`, `max_speed`, creep and stall forces). `carscript.gd` only reads input, calls `drivetrain.update()`, applies the returned force, brakes and steers.

**Constraints from the request.** Preserve the driving physics, engine behaviour and manual transmission. No duplicate controller, no rewrite, no engine swapping, no new transmission functionality. `main.tscn` must keep working.

**Verified before designing:** `grep` shows the nine chassis values are read only inside `carscript.gd` (`_apply_steering`, `_calculate_lateral_grip_force`, `_calculate_resistance_force`, `_calculate_brake_force`), and nothing outside it reads or writes them. `main.tscn` overrides none of them, so moving them into a resource cannot change the existing car as long as the defaults match.

## Goals / Non-Goals

**Goals:**

- A second vehicle is a second `.tres` plus its own scene, not a copy of `carscript.gd`.
- The existing car is bit-for-bit the same car: same mass, same steering, same brakes, same resistance.
- Engine and gearbox settings stay where they are, so the future engine swap has a seam.

**Non-Goals (design level):**

- No `EngineSpecs` / `TransmissionSpecs` resources. They are the natural next step for interchangeability, but no engine is swapped yet and adding them now would either duplicate the working engine's exports or force edits inside `CarEngine` and `Transmission`, both of which this change must leave alone.
- No suspension physics and no `VehicleBody3D` migration.
- No second `Car` node in `main.tscn`: the controller's `@onready` paths (`$car_model/FBX_Root/...`, `../Dashboard/...`) are written for the single-car layout, so a second car is a scene-assembly change, not a configuration change.

## Decisions

### D-1 Copy the resource onto the body in `_ready()`, keeping the old names and defaults

**Decision:** `carscript.gd` gets `@export var stats: VehicleStats` and a public `apply_stats()` that assigns `mass` and the nine values to plain script variables of the same names, initialised to the old export defaults. `_ready()` calls it.

**Rationale:** The physics functions do not change at all - `steering_force`, `brake_force`, `lateral_grip`, `frontal_area` and the rest still read as floats, so the diff is confined to declarations. Keeping the old defaults means a controller with no resource drives exactly as it did before the change, which is both the fallback path (D-3) and the proof that the sedan's tune was not altered in transit: `sedan.tres` repeats the same numbers.

**Alternatives:** read `stats.brake_force` directly in each force function - fewer fields, but it spreads a resource lookup through the physics and forces every default to live in two places, since there would be no resource to fall back to.

**Consequence:** `main.tscn` still carries `mass = 1200.0` on the `Car` node. It is overwritten by `apply_stats()` and is kept as the fallback for a car without a resource, so the two cannot disagree silently for the sedan.

### D-2 Chassis only: engine and gearbox numbers stay on their nodes

**Decision:** `VehicleStats` holds no engine or gearbox values. Idle, redline, torque, ratios, final drive, shift thresholds and the driveline forces stay where they are.

**Rationale:** The request asks for the separation now and interchangeability later. The separation already exists structurally: an engine is a node in a separate scene. Moving its exports into a resource served by nothing yet would create two sources of truth for every engine number while changing no behaviour, and reaching into `CarEngine`/`Transmission` to apply it is exactly the rewrite this change excludes.

**Consequence for the next change:** the engine swap is one `EngineSpecs` resource applied by `CarEngine._ready()`, alongside `stats` here. Nothing in `VehicleStats` will need to move.

### D-3 A car without a resource falls back, with one warning

**Decision:** `apply_stats()` returns early with `push_warning` when `stats` is empty, leaving the script defaults in place.

**Rationale:** The controller is shared and instanced by `main.tscn`; a missing tick in the inspector must not produce a 1 kg car (Godot's default mass) silently or a null dereference every frame. One warning at load names the node, and the fallback values are the previous tune, so even the degraded case is drivable.

### D-4 Steering authority stays a yaw rate, not a wheel angle

**Decision:** The steering field is `max_steering_yaw_rate` (rad/s at full lock), not a maximum steering angle in degrees.

**Rationale:** The car has no steerable wheels. `_apply_steering()` targets a yaw rate and applies a torque toward it; a wheel angle would have nothing to drive. Exporting `max_steering_angle_degrees` now would be dead data that looks live, and converting it into the yaw target would change the steering physics this change must preserve. The doc comment on the field states the unit and the reason, and `steering_force` / `steering_full_yaw_speed` / `lateral_grip` sit with it so one chassis file describes the whole steering feel.

### D-5 Suspension values are carried, labelled inert

**Decision:** Four suspension exports live on the resource - spring stiffness, damping, rest length, max travel - under a `Suspension` group whose doc comment says they change nothing yet.

**Rationale:** The request asks for suspension settings in the chassis resource. The body is a flat `RigidBody3D` with no wheels, so nothing can consume them until the `VehicleBody3D` migration. They are grouped and documented as reserved rather than silently ignored, so a chassis file is complete when wheels arrive and no reader mistakes them for active tuning.

### D-6 Two configurations, one scene

**Decision:** `sedan.tres` (today's car) and `rancher.tres` (heavy, soft, high-drag) both exist; only the sedan is assigned in `main.tscn`.

**Rationale:** The request asks for per-vehicle resources and a test of two noticeably different configurations. The comparison is a measurement, not a second car in the level: a second `Car` node would duplicate the assembly and the `@onready` wiring (D-6 non-goal), and the acceptance criterion is that the *same* controller behaves differently, which the harness measures by swapping the resource.

## Measurements

Headless harness (temporary, deleted after the change): instanced `main.tscn` twice, assigned each resource to the same `Car`, drove it through `Input` as a player would. Braking and steering were run in neutral from an identical set speed (`linear_velocity` along the car's own forward axis) so only the chassis differs.

| Measurement | Sedan (1200 kg) | Rancher (2600 kg) |
|---|---|---|
| Speed after 2 s of full throttle in 1st | 18.5 km/h | 7.2 km/h |
| Speed after 4 s | 22.1 km/h | 15.5 km/h |
| Braking 90 km/h to rest, brake held | 40.3 m / 3.23 s | 47.3 m / 3.82 s |
| Peak yaw rate at 54 km/h, full right lock | 1.18 rad/s | 0.69 rad/s |

Interpretation:

- The 2 s figures follow the mass ratio: 5400 N pulls 1200 kg at about 3.2 m/s² in light-acceleration mode (the 7x force scale) and 2600 kg at about 1.5 m/s².
- The sedan plateaus at 22.1 km/h in 1st because light acceleration caps engine speed at 3200 RPM and 1st gear reaches that at roughly 22 km/h; the rancher is still climbing at 4 s. Per-gear speed limits belong to the drivetrain and are unchanged by this change.
- Mean deceleration is 7.7 m/s² for the sedan and 6.5 m/s² for the rancher, matching `brake_force / mass` (7.5 and 6.15) plus the extra resistance of the heavier, larger body.
- The yaw peaks land on the configured `max_steering_yaw_rate` (1.2 and 0.75) within the lateral-grip damping, confirming the resource is what sets steering authority.

## Sanity checks

- Force and mass: peak 1st-gear force is `max_engine_force = 5400 N` for both cars, so the 2600 kg body's peak acceleration out of the resource is 2.08 m/s², a plausible heavy-truck figure.
- The sedan's every value equals the table in Context, so no tuned number moved.
- The engine still stalls when lugged and idles when released: the harness's launch through the clutch reached 1st gear at 1111 RPM without stalling, and the engine state machine is untouched.
- Anything about how the two cars *feel* needs a manual playtest.
