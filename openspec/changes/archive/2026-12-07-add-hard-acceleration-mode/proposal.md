# Proposal: Light and hard acceleration modes

## Why

The car has one drive mode: `W` opens the throttle and the engine runs to the redline, and a single sound lane answers it. The request is a second, harder mode. Light acceleration is the default and should pull away gently, holding about 3200 RPM instead of running to the limit; hard acceleration should use the whole rev range. `Ctrl` toggles between them, and each mode sounds different: the same attack / held loop / release structure as the light lane, with its own three tracks.

## What changes

- **`Ctrl` toggles the acceleration mode.** A new `toggle_acceleration_mode` input action, read once per physics frame beside the other edge inputs.
- **Light acceleration caps engine speed at `light_acceleration_rpm` (3200 RPM).** The cap replaces the redline in the engine's rev limit, so the existing limiter cuts torque at 3200 instead of 6500. The limiter fires exactly at the cap in light mode, with no band, so the car reaches 3200 in every gear rather than settling a band below it.
- **Light acceleration is also gentler.** The drive force is scaled by `light_acceleration_force_scale` (0.7), so the car pulls away and builds speed more slowly below the cap. Hard acceleration keeps the full torque and the whole rev range.
- **A second acceleration sound lane.** `scripts/audio/hard_acceleration_audio.tscn` is the same `AccelerationAudio` script with the three hard tracks, instanced next to the light lane.
- **A lane is selected, not both active.** `AccelerationAudio.update()` takes a `selected` flag; a lane that is not selected is silent and forgets the throttle, so switching mode while `W` is held starts that mode's attack track.
- **The idle loop yields to whichever lane sounds**, which is now the OR of both `is_active()` flags.

## Impact

- `scripts/vehicle/engine.gd`: `light_acceleration_rpm` export, `set_light_acceleration()`, `is_light_acceleration()`, `get_rev_limit_rpm()`, `get_limiter_band_rpm()`, and the rev limit used for the free-rev target, the target clamp, the reported RPM clamp and the limiter. Also `rpm_fall_response`, so engine speed drops faster than it rises.
- `scripts/vehicle/drivetrain.gd`: `toggle_acceleration_mode()`, `is_light_acceleration()` and `light_acceleration_force_scale`, delegating to the engine, so the vehicle still talks to the coordinator only.
- `carscript.gd` (shared script - needs team coordination): one new export, one new edge input, the two lane updates replacing the single one, and the mode readout on the dashboard.
- `main.tscn`: one `Modelabel` in the dashboard.
- `scripts/audio/acceleration_audio.gd`: `update()` gains the `selected` argument.
- `scripts/audio/hard_acceleration_audio.tscn` (new), `main.tscn` (one instance plus its export path), `project.godot` (one input action), `Sounds/car_sounds_acceleration_hard_loop.mp3.import` (`loop=true`).
- Supersedes the "Only light acceleration exists" requirement of `add-light-acceleration-sounds`.

## Out of scope

- No gearbox, clutch, braking or resistance difference between the modes. The only differences are the rev limit and the drive-force scale, both on the drivetrain side.
- No saving the selection between runs.
- Reverse (`S`) has no lane and no rev cap of its own.

## Risks

- **The light cap stops the car short in high gears.** A 3200 RPM limit in 5th or 6th caps road speed well below the drag-limited top speed, and the car cannot reach the top of the range without switching to hard. That is the requested behaviour, but it changes how the car drives in normal cruising; it needs a playtest, not an assumption.
- **Genteel torque makes the top of 6th slow to reach.** At 0.7 the force in 6th is about `742 N` against `446 N` of resistance at the cap speed, so the last stretch to 3200 takes several seconds. The scale is an export; lowering it much further would make 6th unable to reach the cap at all.
- **Shifting under the light cap.** Gear-speed bands are still checked against `redline_rpm`, so an upshift into a gear whose 3200 RPM speed is above the current speed is accepted, and the limiter then holds the car there.
