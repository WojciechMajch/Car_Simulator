---
name: godot-gdscript-conventions
description: Use whenever writing or editing GDScript, scenes (.tscn) or project settings in the car simulator. Covers script structure, typing, signals, node references, safe .tscn editing, and how to handle the existing scripts.
---

# GDScript and scene conventions

This is an existing project. Read the current scripts and scenes before changing anything, and make small, reviewable edits.

## Existing code

- Today's scripts are `carscript.gd` (vehicle, input, engine, HUD in one file) and `CameraFollowCar.gd`.
- Do not rewrite or move them in the same change that adds a feature. Extract components step by step: create the new component, switch the vehicle script to use it, check that behaviour is unchanged, then remove the old code.
- Keep the current export names and input action names unless the change explicitly renames them. If you rename something, update every scene and script that references it.
- Treat `carscript.gd` as a shared script: list it in the proposal whenever a change touches it.

## Structure

- One system per script, one responsibility each (engine, clutch, transmission, HUD, camera).
- New scripts go under `scripts/` in subfolders by system (e.g. `scripts/vehicle/`, `scripts/ui/`). Check the project's actual layout first and follow it if it differs.
- File names in `snake_case.gd`. Add `class_name` (PascalCase) only for types other scripts need to reference.
- Prefer small components (child nodes or Resources) over inheritance chains.

## Style

- Use static typing everywhere: typed variables, parameters and return values, and typed arrays (`Array[float]`).
- Constants in `UPPER_SNAKE_CASE`, variables and functions in `snake_case`, signals in past tense (`engine_stalled`, `gear_changed`).
- Every tunable value is an `@export` with a sensible default, grouped with `@export_group`. Use Resources (e.g. `Curve`) for data like torque curves.
- No magic numbers and no duplicated constants. If a value is derived from another (e.g. a ratio from `gear_ratios`), compute it.
- Use `_physics_process` for anything that affects physics or reads input to drive it. Use `_process` for visuals and HUD.
- Read each input action in one place only. Do not mix polling and `_input` for the same action.

## Communication between nodes

- Signals up, method calls down. Components emit signals, and the parent or a coordinator connects to them.
- Do not hard-code long paths such as `$"../Dashboard/panel/..."`. Use an `@export var x: Node` (or `NodePath`) assigned in the scene, or a unique name (`%Name`). Missing references should fail with a clear `push_error` or assert, not a null dereference.
- UI reads vehicle state through signals or getters. Vehicle code must not depend on the HUD existing.

## Editing .tscn and project.godot

- Make minimal edits. Do not reformat or reorder the file, and do not touch `uid=` values or `ext_resource` IDs.
- When adding a node, make sure the parent path exists, and add the script as an `ext_resource` with a unique ID.
- Prefer adding new scenes or scripts over restructuring large existing scenes. Do not edit the huge exported model scenes by hand.
- When adding an input action, add it to `project.godot` with the same format as the existing ones, and mention it in the design.
- If a scene change is risky to do as text, describe the editor steps for the user instead of guessing.

## Checking your work

- Re-read each edited file and check for typos in node paths, signal names and exported variable names.
- If Godot is available on the command line, run a headless project load to catch parse errors. If it is not, say so and list what the user must verify in the editor.
- Anything about runtime or driving behaviour is "needs manual playtest". Do not claim it works.