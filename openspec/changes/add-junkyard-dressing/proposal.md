# Proposal

## Why

The three yards were bare concrete boxes. A stylized desert junkyard look makes them recognisable places, and seeded variation keeps them apart.

## What Changes

- `JunkyardDecor` (child "Decor" of the junkyard scene) dresses each yard from its variation seed: corrugated sheets on both faces of the walls (palette per yard), a gate arch with "JUNKYARD" and the yard name, wreck piles from the salvage wreck meshes, a crawler crane with a wreck on its magnet, a car crusher with flattened stacks, tyre stacks, barrel groups, loose junk, oil stains, a dirt/gravel floor shader and night lamps.
- Office shack (corrugated, door, window, roof, shelf, till, light) around the counter; the counter moves into it.
- Nothing with collision in the clear zones (red zone and way to it, drive from the gate, bay rows, gate opening). Repeated things are MultiMesh with visibility ranges.
- Lamps switch on while the sun (DesertAtmosphere `sun_elevation_degrees`) is below 6°.

## Capabilities

### New Capabilities
- `economy/junkyard-dressing`

## Impact

- New: `scripts/world/junkyard/junkyard_decor.gd`, `junkyard_meshes.gd`, `junkyard_ground.gdshader`, `sheet_metal.gdshader`, `oil_stain.gdshader`.
- `scenes/junkyard/junkyard.tscn`: Decor node, counter and its sign moved into the shack.
- Not touched: vehicles, engine, island scatter, the junkyard model file.
