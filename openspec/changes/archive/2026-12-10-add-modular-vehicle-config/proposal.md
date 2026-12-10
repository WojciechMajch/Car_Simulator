# Proposal

## Why

A second vehicle today would mean editing the shared controller. Every chassis number the car drives with - mass, steering authority, brake force, rolling resistance, drag coefficient and frontal area - is an `@export` on `carscript.gd`, so two cars cannot carry different handling without either duplicating the script or leaving one car's values on the other. The body's mass is the sharpest case: it is a scene property on the single `Car` node, so a heavier vehicle means editing the scene that the existing car uses.

The drivetrain is already modular (`CarEngine`, `Clutch`, `Transmission` under `drivetrain.tscn`, each with its own settings). The chassis is the piece that is still welded to one vehicle.

## What Changes

- **A chassis resource exists.** `scripts/vehicle/vehicle_stats.gd` defines `VehicleStats extends Resource` with exported mass, steering, brake and resistance values, plus the four suspension values for the coming `VehicleBody3D` migration. It is exported on the controller as `stats`.
- **The controller reads it.** `carscript.gd` keeps one `Configuration` export group, applies `stats` in `_ready()` through a public `apply_stats()`, and then reads plain floats in the physics loop. The old chassis `@export`s disappear from the script and their values and doc comments move into the resource; the physics, the force functions, the drivetrain calls and the dashboard are untouched.
- **Two vehicles exist as data.** `resources/vehicles/sedan.tres` reproduces today's tuned values exactly, and `resources/vehicles/rancher.tres` configures a heavy, softly-steering truck. `main.tscn` assigns the sedan, so the existing car behaves as it did.
- **Engine and gearbox stay out of it.** Idle, redline, torque, ratios and final drive remain on the `CarEngine` and `Transmission` nodes of `drivetrain.tscn`. `VehicleStats` holds no drivetrain numbers, which is what keeps an engine movable to another vehicle later.

### Not in this change

Engine or gearbox swapping, a second car instance in `main.tscn`, real suspension (spring, damper, wheel travel) driving the body, the `VehicleBody3D`/`VehicleWheel3D` migration, a torque curve, per-vehicle engine force on the `Drivetrain`, tire data, HUD changes and any retune of the drivetrain.

## Capabilities

### New Capabilities

- `vehicle/configuration`: where a vehicle's chassis numbers live, how the controller applies them, what happens without a resource, the separation from engine and gearbox settings, and the requirement that two configurations produce different behaviour.

### Modified Capabilities

None. `vehicle/braking` and `drivetrain/resistance` describe their values as exported, which stays true: they are now exported on the chassis resource instead of on the controller. Neither behaviour nor any threshold changes.

## Impact

- **`carscript.gd` (shared script - needs team coordination).** The `Steering`, `Resistance` and `Braking` export groups are replaced by one `Configuration` group holding `stats: VehicleStats`; the nine values remain as plain script variables with the same names and the same defaults, filled by `apply_stats()`. A new `_ready()` calls it. No force formula, input read, drivetrain call or dashboard line changes.
- **`main.tscn`.** One `ext_resource` for `sedan.tres` and one `stats =` line on the `Car` node. No node, transform, shape or value is added or removed; `mass = 1200.0` stays as the fallback for a car with no resource.
- **New files.** `scripts/vehicle/vehicle_stats.gd`, `resources/vehicles/sedan.tres`, `resources/vehicles/rancher.tres`.
- **Preserved behaviour.** The sedan's mass, steering, brake and resistance are copied value for value, so acceleration, per-gear top speeds, braking distance, clutch bite, engine braking, creep, stalling, shifting, audio and the dashboard stay as they are.
