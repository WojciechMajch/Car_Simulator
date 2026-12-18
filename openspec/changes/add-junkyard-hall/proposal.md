# Proposal

## Why

The big orange building from `Models/Junkyard` did not fit the rusty junkyard look, and the counter sat in a small shack.

## What Changes

- `Junkyard` frees the model nodes `Building`, `Text`, `pillar_1` and `pillar_2` before it builds the trimesh collision.
- `JunkyardDecor` builds a corrugated office hall (14 x 18 m) where the building stood, west of the red zone: rusty sheet walls inside and out, sloped roof, an awning on wooden posts, a door swung open, a big window, an "OFFICE" sign, a roof sign "JUNKYARD - AUTO SALVAGE" with the yard's name, a ROUTE 9 sign, licence plates, a stop sign and warning signs, an AC unit and a vent on the roof, shelves and a car inside, a carport with a rusty car, a forklift, a water tower behind the hall, and barrels, crates on pallets, a wheelbarrow and a tyre stack in front. Style follows `docs/junkyard_ref.png`, with no real brands.
- The counter and vendor move into the hall behind the big window.
- Repeated props (tyres, barrels, crates, pallets, junk, wrecks) are MultiMeshes with visibility ranges; the hall is two merged meshes.

## Capabilities

### New Capabilities
- `world/junkyard-hall`

## Impact

Shared files: `scenes/junkyard/junkyard.tscn` (counter position), `junkyard.gd`, `junkyard_decor.gd`.

Tests: `tools/test_junkyard.gd` (clear zones free, counter and vendor in the hall, open doorway, vendor visible through the window from the yard, old building gone, roof sign, signs, multimesh crates).
