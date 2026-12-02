---
name: godot-verification
description: Use before marking any car simulator task done, and when writing the tasks or test plan of a change. Defines what can be checked automatically, what needs a manual playtest, and how to report results honestly.
---

# Verification

You cannot drive the car. Separate what you verified from what the user must test.

## What you can check

- Re-read every edited file for typos in node paths, signal names, exported variables and input action names.
- Confirm that every `ext_resource` path and `preload`/`load` path points to a file that exists.
- Confirm that every input action used in code exists in `project.godot`.
- If Godot is on the command line, run a headless project load and fix any parse errors it reports (e.g. `godot --headless --quit` from the project root). The exact flags can differ between Godot versions and installs. If the command fails because Godot isn't found, say so and don't guess.
- Check calculations by hand: speed at redline per gear, peak acceleration, units (rad/s vs RPM, m/s vs km/h).

## What needs a manual playtest

Mark all of this as "needs manual playtest" in the tasks and in your final report:
- Driving feel: acceleration, steering, grip, suspension behaviour, how the clutch bites.
- Stalling, starting and idle behaviour.
- Whether the HUD values look right while driving.
- Anything involving collisions, slopes or wheel contact.

## Playtest checklist template

For each change that affects driving, add a short checklist to the tasks, for example:
1. Start the scene and confirm the car sits on the ground and does not jitter.
2. Start the engine (I), and check that RPM rises to idle and stays there.
3. Hold the clutch (Shift), select 1st (E), release gently, and check that the car moves off without stalling.
4. Dump the clutch at idle in 3rd, and check that the engine stalls.
5. Shift through the gears, and check that RPM and speed on the HUD stay consistent.
Adjust the steps to the actual change.

## Reporting

- List what you checked and how, then what you could not check.
- Never write "works" or "fixed" for something only a playtest can confirm. Write "implemented, needs playtest".
- If a check fails, report the failure and don't tick the task.