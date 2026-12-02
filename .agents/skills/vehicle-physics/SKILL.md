---
name: godot-vehicle-physics
description: Use when migrating the car to, or tuning, VehicleBody3D / VehicleWheel3D in the car simulator (mass, wheels, suspension, grip, steering, brakes, applying engine force). Includes migration rules for the existing RigidBody3D car and a tuning order.
---

# Vehicle physics (VehicleBody3D / VehicleWheel3D)

## Status of the project

- The car is currently a `RigidBody3D` named `Car`, with `carscript.gd` applying a central force. Wheels are cosmetic meshes rotated by the script. There is no VehicleBody3D yet.
- The project uses Jolt. VehicleBody3D is believed to work with it, but this has not been verified in this project. The first migration task must be a minimal test scene: a VehicleBody3D with four wheels on a flat floor. Check that it sits still, accelerates, steers and brakes before doing anything else.
- Godot documents VehicleWheel3D as having known issues and not being meant for realistic vehicle physics. Do not promise realistic tyre behaviour. Tune for plausible and stable.

## Migration rules (this is an existing project)

- Do the migration as its own change, before drivetrain work.
- Keep the node name `Car`, its position directly under `Main`, and its script path. The camera target (`../Car`) and the HUD lookup (`../Dashboard/...`) depend on this.
- Change the node type from `RigidBody3D` to `VehicleBody3D`, and change the script to `extends VehicleBody3D` so it can use `engine_force`, `brake` and `steering`. `VehicleBody3D` inherits `RigidBody3D`, so the other code keeps working.
- Add four `VehicleWheel3D` children. Move the existing wheel meshes under them, so the wheels rotate and steer by themselves.
- Remove the manual `rotate_x` wheel code once the meshes sit under VehicleWheel3D, otherwise the wheels spin twice.
- Remove the old central-force driving code in the same change. Never leave both force systems active.
- Keep the existing input action names. A `brake` action does not exist yet, so adding one is a design decision that must be mentioned in the proposal.
- The origin of the VehicleBody3D is its center of gravity. The current model sits at y +2.294 and the collision box at y 2.97, so check where the origin ends up and keep it low. Do not move the wheel meshes by guesswork. Check their positions against the model.
- Keep the active collision shape. Leave the disabled concave shape alone unless the change is about it.

## Setup checklist

1. **Mass.** Set `mass` explicitly (e.g. around 1000 to 1500 for a car). The default is 1 kg, which makes every force value meaningless.
2. **Wheels.** Set `wheel_radius` to match the mesh. Set `use_as_traction` on the driven wheels and `use_as_steering` on the front wheels.
3. **Wheel position.** Put the wheel origin at the position it takes when the suspension is fully compressed, and use `wheel_rest_length` to lower it. Do not set rest length to 0.
4. **Suspension.**
   - `suspension_travel`: roughly 0.1 to 0.3 m.
   - `suspension_max_force`: more than a quarter of the mass, and 3 to 4 times that usually works well.
   - `suspension_stiffness`: below about 50 for a road or off-road car, higher for sporty cars.
   - Damping: compression lower than relaxation, with relaxation slightly higher. Damping units and the sensible values changed between Godot versions, so check the documentation of the installed version.
5. **Grip.** `wheel_friction_slip` defaults to 10.5. The documentation recommends starting at 1.0 and adjusting from there. Lower values at the rear make the car slide more.
6. **Roll.** `wheel_roll_influence` (default 0.1) controls body roll. Lower values make rollovers less likely.

## Applying forces

- Engine force: set `VehicleBody3D.engine_force`, which is shared by the traction wheels. A negative value drives backwards.
- Brake: `VehicleBody3D.brake` (or the per-wheel value). The documentation suggests 25 to 30 for hard braking on a 1000 mass car, so the units scale with mass.
- Steering: `VehicleBody3D.steering` in radians. Limit it (e.g. 0.3 to 0.5 rad) and reduce it with speed. Move it smoothly towards the target instead of snapping.
- Wheel speed: `VehicleWheel3D.get_rpm()`. Contact: `is_in_contact()`. Slip: `get_skidinfo()`.
- `engine_force` is not documented as plain Newtons. Calibrate it: measure the real acceleration, and compute a single `force_scale` export that maps the drivetrain's wheel force to `engine_force`. Keep that factor in one place.
- Gears are not simulated by the node. The drivetrain code (see `drivetrain-modeling`) decides the force, and VehicleBody3D only applies it.

## Tuning order (change one thing at a time)

1. Mass and wheel radius.
2. Suspension so the car sits level and does not bottom out or bounce.
3. Grip: no sliding at rest, no ice-skating when driving.
4. Steering limits and speed scaling.
5. Brakes.
6. Engine force scale, then the drivetrain.

## Verification

- Everything about handling is "needs manual playtest". Provide a playtest checklist: rests without jitter, drives straight, steers, brakes in a straight line, does not flip at moderate speed, behaves on slopes.
- Record the values that were set and why, in the design or the tasks.