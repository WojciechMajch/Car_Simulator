# Tasks

## Part 1: hook, slots, install/remove
- [x] 1.1 Drivetrain/fuel hook (approved).
- [x] 1.2 Slot and layout resources, default layout, per-model layouts.
- [x] 1.3 Parts state, rig (engine meshes, battery box, service point icon grid), service as the authority.
- [x] 1.4 Hold-F targets with progress bar and highlight in VehicleInteraction; parts panel.
- [x] 1.6 Closed hood: targets fully off, F unchanged; closing mid-way cancels.
- [x] 1.5 Tests: wiring, intact = 1.0, hood/service point, rules, hold-F remove/install, conditions, inventory stacks.

## Part 2: effects
- [x] 2.1 No battery = no start; misfire (seeded); power/fuel factors; overheating with HUD warning.
- [x] 2.2 Worn/missing parts on junkyard and parked cars (seeded); car price by part condition.
- [x] 2.3 Tests.

- [x] 2.4 Missing parts table (missing_effects.tres): no start (battery click, crank otherwise), per-plug power loss and misfires, piston limp and stall, air/oil filter, radiator; reason in the message.
- [x] 2.5 Spark plugs per cylinder (count from the engine model).
- [x] 2.6 Buy price by condition with dealer markup (no buy-sell profit); price tag shows condition.
- [x] 2.7 Engine bay: pulsing see-through ghosts with outline and labels for empty slots, green/grey for the held part, worn marks, panel row focus, temperature in the panel; service point grid colours.
- [x] 2.8 Engine smoke (steam, oil, soot) as a 0..1 state value that builds and fades; particles read only that value; smoke.tres; hiss at strong steam.

## Part 3: finding parts
- [x] 3.1 Searchable wrecks with loot tables; part pickups at POIs; respawn (own change: add-wreck-loot).
- [x] 3.2 Tests (tools/test_loot.gd).
