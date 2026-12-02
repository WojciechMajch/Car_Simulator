# Proposal

## Why

Two gaps were left by `add-gear-speed-bands-and-stalling`.

**A stalled car coasts.** That change's D-6 decided that nothing new slows a stalled car: drive force and engine braking are `0`, and only rolling resistance, drag and the pedal brake act. Measured, that means a stall at `19.8 km/h` in 6th still rolls at `18.7 km/h` two seconds later - the engine dies and the car keeps going almost as if it were in neutral. The request is for the car to lose speed quickly and stop.

**Releasing the clutch in 1st at idle stalls the car.** The stall rule floors the RPM target at `throttle_support_rpm * throttle`, so with the throttle closed nothing holds the engine up. Measured, a closed-throttle clutch release from rest in 1st stalls after `0.28 s`. The request is for that exact action to creep the car forward at about `8 km/h` instead - the idle creep of a real manual in 1st.

## What Changes

- **A stalled engine brakes the car.** `CarEngine` records the stall (`_stalled`, exposed as `is_stalled()`) separately from an engine switched off with the key. While the car is stalled, in gear and coupled, `Drivetrain._calculate_wheel_force()` returns `-sign(speed) * stall_braking_force * engagement * fade` instead of `0`: `12000 N`, about `1.0 g` on the `1200 kg` car, fading out below `stall_braking_epsilon = 0.5 m/s` so it cannot push the car backwards. A stall at `20 km/h` stops in about half a second instead of coasting.
- **Only a stall brakes, not a key-off.** `engine_start_stop` still stops the engine with `_stalled` false, so switching the engine off while rolling keeps the old coasting behaviour.
- **Idle creep in 1st.** With the engine running, 1st gear selected, the throttle closed and the clutch released, `Drivetrain` adds a forward wheel force of up to `creep_force = 2500 N` that fades out over `creep_fade_band = 0.7 km/h` below `creep_speed = 8 km/h`. The car pulls away from rest on its own and settles at about `7.8 km/h`.
- **The engine is not dragged down during creep.** The clutch in this model has no slip state: engagement blends engine speed straight toward driveline speed, so creep would drag the engine to `0 RPM` and stall it. While creeping, `Drivetrain` presents the engine with a driveline speed of at least the creep speed's driveline speed (`1156 RPM` in 1st), standing in for the slipping clutch and keeping the engine above `stall_rpm`.
- **Creep is 1st gear only and closed throttle only.** Pressing `accelerate` leaves it off, so a full-throttle launch still measures exactly `5400 N` in 1st. Reverse, neutral and 2nd-6th are unchanged.
- **Nothing else changes.** Ratios, `max_speed`, the stall condition and its grace period, `throttle_support_rpm`, shift rules, rev-matching, engine braking, the limiter, resistance, pedal braking, steering, `carscript.gd`, the scenes and the HUD layout stay as they are.

### Supersedes in part

- The coasting decision (D-6) and the "closed-throttle release from rest stalls" scenario in `add-gear-speed-bands-and-stalling` are replaced by stall braking and idle creep. The gear ratios, the `240 km/h` cap and the stall rule itself stand.

### Not in this change

A starter motor or cranking state, a real clutch slip/torque-capacity model, a torque curve, creep in reverse or in other gears, a stall warning light, and any HUD change.

## Capabilities

### New Capabilities

- `drivetrain/stall-braking`: what a stall does to the car's speed, how strongly it brakes, how it fades out at a standstill, and why a key-off engine does not brake.
- `drivetrain/idle-creep`: the 1st-gear creep condition, the force it applies, the speed it settles at, the engine-speed floor that keeps it from stalling, and where it does not apply.

### Modified Capabilities

None. `drivetrain/engine-stalling` and `drivetrain/gear-ratios` keep their behaviour except for the two scenarios this change supersedes.

## Impact

- **`scripts/vehicle/engine.gd` (shared script - needs team coordination).** Adds `_stalled` state, sets it in `stall()`, clears it in `set_running(true)`, and adds `is_stalled()`. The stall condition, grace period and RPM model are untouched.
- **`scripts/vehicle/drivetrain.gd` (shared script - needs team coordination).** Adds an `Idle Creep` group (`creep_speed`, `creep_force`, `creep_fade_band`, `creep_max_throttle`), a `Stall Braking` group (`stall_braking_force`, `stall_braking_epsilon`), the `KMH_PER_MS` constant, the creep driveline-speed floor in `update()`, the stall-brake and creep terms in `_calculate_wheel_force()`, and an `is_stalled()` getter.
- **`scripts/vehicle/transmission.gd` (shared script - needs team coordination).** Adds `is_first_gear()`, derived from the gear map like the existing names.
- **`carscript.gd` and scenes.** Unchanged. No new input actions, no export overrides, and the single `apply_central_force` stays the only force application.
- **Preserved behaviour.** Neutral idle, full-throttle launches, stalling by braking or lugging in 2nd-6th, restarting with `engine_start_stop`, reverse, shift admission and timing, rev-matching, engine braking, the limiter, resistance, pedal braking, steering and the HUD.
