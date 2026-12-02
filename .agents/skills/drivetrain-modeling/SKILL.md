---
name: drivetrain-modeling
description: Use when designing or changing the car simulator's engine, clutch, transmission, ignition/starter, RPM, or stalling logic. Defines the torque chain, clutch model, state ownership, and sanity checks so all drivetrain changes stay consistent.
---

# Drivetrain modeling

The drivetrain is one chain. Every change to the engine, clutch, gearbox or starter must fit this chain, not bypass it.

## The chain

1. **Engine** produces torque from RPM and throttle: `torque = torque_curve(rpm) * throttle`. At zero throttle it produces negative torque (engine braking), so lifting off slows the car.
2. **Clutch** transmits torque from engine to gearbox, limited by capacity: `capacity = engagement * max_clutch_torque`. Engagement is a value from 0 to 1, never a boolean.
3. **Transmission** multiplies torque: `gear_ratio * final_drive * efficiency`. Neutral transmits nothing.
4. **Wheels** turn torque into force: `force = wheel_torque / wheel_radius`, applied only to traction wheels.

Engine RPM is a state with its own inertia. It is not recomputed from scratch each frame for the HUD.
- **Clutch engaged:** RPM is pulled toward the driveline RPM, `wheel_rpm * |gear_ratio| * final_drive`.
- **Clutch disengaged or neutral:** RPM follows throttle against inertia and friction.
- **Clutch slipping:** the transmitted torque is clamped to the clutch capacity, and RPM sits between the two values.

## Engine states

`OFF -> CRANKING -> RUNNING -> STALLED (-> OFF)`
- **Cranking:** the starter drives RPM to a cranking value for a limited time. The engine starts when RPM and conditions are met. Add fuel or battery later as preconditions, not as new states.
- **Stall:** RPM falls below `stall_rpm` while running (e.g. clutch dumped in 3rd gear at low speed) -> engine OFF, torque 0, HUD shows 0 RPM.
- **Rev limiter:** above `redline_rpm`, cut torque. Do not rely on a speed cap.

## Shifting

- Shifts are allowed only when clutch engagement is below a threshold (an export). Otherwise reject the shift, or model grinding later. Do not silently accept it.
- Shifting into reverse while moving forward fast is rejected or penalised.
- A shift takes a short time, with torque transmitted as 0 during it.

## Architecture

- Separate components: `Engine`, `Clutch`, `Transmission`, plus one `Drivetrain` coordinator. The vehicle script talks to the coordinator only.
- Each component owns its state and exposes it through getters and signals (`engine_started`, `engine_stalled`, `gear_changed`, `rpm_changed`).
- Read input in one place, in `_physics_process`. Do not mix `_input` and polling for the same action, because that causes stale-state bugs.
- Use SI units internally (rad/s, N*m, m). Convert to RPM and km/h only at the HUD boundary.
- No magic numbers. Every constant is an `@export` or a Resource (e.g. a torque-curve `Curve`).
- Keep existing export names where they still make sense (`gear_ratios`, `final_drive`, `idle_rpm`, `redline_rpm`), and make them actually drive behaviour.

## Applying force to the vehicle

- Use the built-in `VehicleBody3D` / `VehicleWheel3D` properties (`engine_force`, `brake`, `steering`, `use_as_traction`). Check in the docs whether `engine_force` applies per traction wheel, then split the total accordingly.
- Read wheel RPM from the wheels (`VehicleWheel3D.get_rpm()`) when available.
- Set the vehicle's mass. Forces tuned against Godot's default of 1 kg are meaningless.

## Sanity checks (put these in the design and tasks)

- Speed at redline per gear: `v = redline_rpm * 2*PI*wheel_radius / 60 / (gear_ratio * final_drive)`. Gears must overlap sensibly, and top speed should match the design.
- Peak force at the wheels in 1st gear divided by mass gives the maximum acceleration. It should be plausible (roughly 0.3 to 0.8 g).
- The car must idle without stalling, stall when lugged, and creep with the clutch engaged at idle.
- Anything about driving feel is marked "needs manual playtest" in the tasks. The agent cannot feel it.

## Build order (matches project priorities)

1. Replace the force lookup with the chain above (engine torque curve, clutch engagement, ratios).
2. Add starter and engine states.
3. Add stalling and the rev limiter.
4. Extend with removable-part effects (e.g. missing part -> reduced torque or no start).