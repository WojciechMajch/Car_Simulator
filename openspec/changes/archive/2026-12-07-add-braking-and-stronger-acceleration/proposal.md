# Proposal

## Why

The car now holds the right top speed per gear, but it gets there slowly and it cannot stop: 1st gear applies 1800 N to a 1200 kg body, which is 1.35 m/s² (0.14 g) and takes about 14 s to reach the 68.7 km/h gearing limit, and the only way to slow down is to wait for rolling resistance and drag. A driving simulator needs both a car that pulls and a brake that works, and the braking gap is the more serious one - there is no input that decelerates the car at all while it rolls forward.

## What Changes

- **Full-throttle tractive force is raised.** `max_engine_force` on the `Drivetrain` goes from `1800.0` N to `5400.0` N, which is the one value that scales 1st gear's force directly and every other gear in proportion to its ratio. Peak acceleration in 1st becomes 4.35 m/s² (0.44 g) and reachable redline time drops from about 14 s to about 4.4 s. Per-gear top speeds do not change: they are set by the redline and the rev limiter, not by the force value. Top gear's drag-limited equilibrium moves from about 153 km/h to roughly 295 km/h, so `max_speed = 180` km/h becomes the binding limit in 4th again instead of an unreachable safety net.
- **A brake input is added.** A new `brake` input action (Space) decelerates the car while moving in either direction, with an exported `brake_force` on `carscript.gd` (default `9000.0` N, about 0.77 g at 1200 kg). The force opposes travel, fades out as speed approaches zero and is clamped to the momentum available in one physics step, so holding the brake at a standstill cannot push the car backwards.
- **Braking joins the single force function.** The brake force is summed with the drive, resistance and lateral-grip terms inside `_apply_drivetrain_force()`, which stays the only caller of `apply_central_force`, so the later `VehicleBody3D` migration still replaces exactly one place.
- Braking works regardless of gear, clutch or engine state: it is a property of the car, not of the drivetrain.

### Not in this change

ABS, brake force distribution, brake fading, handbrake, brake lights or HUD indication, wheel lock-up or tyre slip, engine braking below the redline, a torque curve, the `VehicleBody3D` migration, and any change to gear ratios, shift rules, steering, the clutch or the rev limiter.

## Capabilities

### New Capabilities

- `vehicle/braking`: the brake input, the deceleration it produces, how it scales with the exported force and the car's mass, and the two boundary rules that keep it from reversing the car or bypassing the single force function.

### Modified Capabilities

None. The stronger acceleration is a change to a tuned value (`max_engine_force`), not to the behaviour contract: full-throttle force in the lowest forward gear still equals `max_engine_force`, and higher gears still scale by the ratio to the lowest gear. Those requirements already live in the in-flight `drivetrain/transmission` delta of `improve-manual-transmission`.

## Impact

- **`scripts/vehicle/drivetrain.gd` (shared script - needs team coordination).** One exported default changes: `max_engine_force: 1800.0` → `5400.0`. The force chain, the over-rev braking and every other export stay as they are. `drivetrain.tscn` overrides none of these values, so the new default is the value the scene uses.
- **`carscript.gd` (shared script - needs team coordination).** Gains a `Braking` export group with `brake_force`, a `_calculate_brake_force()` helper, reads the `brake` action once per frame in `_physics_process`, and passes it into the existing single force function. `_apply_drivetrain_force()` keeps its name and remains the only `apply_central_force` call; it takes one extra argument.
- **`project.godot`.** One new input action, `brake`, bound to Space. The eight existing actions (`accelerate`, `reverse`, `steer_left`, `steer_right`, `clutch`, `shift_up`, `shift_down`, `engine_start_stop`) keep their names and bindings - no action is renamed or rebound. This is the first change to the input map since the transmission work, and it is additive.
- **`main.tscn`.** Unchanged. The new export takes its default from the script.
- **Preserved behaviour.** Gear ratios, final drive, wheel radius, redline speeds, rev limiter, over-rev braking, shift rules and timing, clutch bite, steering, camera, resistance, dashboard layout and text, and the mass.
