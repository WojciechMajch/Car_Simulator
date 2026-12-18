# Proposal

## Why

Phase 3 of the low-poly look (docs/ART_STYLE.md): vegetation, rocks, props, POIs and junkyards use the shared low-poly material and the palette, so the world reads as one style.

## What Changes

- `lowpoly.gdshader` gains `snap_to_palette` (vertex colour times `tint` moved to the nearest of the 32 palette colours, once per face in the vertex stage) and `sway_strength` (wind for vegetation). Rust patches are about 1 m wide, so corrugated sheets do not stripe.
- New material variants: `lowpoly_rust.tres`, and `vegetation_toon.tres` / `foliage_wind.tres` now use the low-poly shader. `prop_toon.tres`, `stylized_foliage.gdshader`, `sheet_metal.gdshader` and `salvage_metal.gdshader` are removed.
- `IslandMaterials.prop()` returns a tinted, snapped low-poly material (cached per colour). Highway, camps, landmarks, props and details use it unchanged.
- Wrecks, scrap, junkyard sheet metal and POI sheet metal share `SalvageMeshes.material()` (= `lowpoly_rust.tres`). The per-instance `corrosion_seed` is gone: rust faces come from the world position, so copies still differ, and the instance-uniform buffer no longer overflows.
- Junkyard floor: 3 m triangles of palette sand tones; the layout paint is snapped to the palette.
- Junkyard: two faceted scrap heaps with half-buried wrecks, sheets, tyres and parts, with collision, on the old building spots.
- Vegetation: umbrella acacias (`IslandMeshes.acacia`) replace half of the Joshua trees. Grass tufts use palette tones.
- Environment: warm ambient light, so sand in shadow stays sand-coloured.
- Not changed: vehicles and their parts (Phase 4), lamps and glass (own simple materials), the legacy `main.tscn` world scripts (`terrain.gd`, `highway.gd`, `desert_scatter.gd`).
- Water: the island has no open water, so nothing is built. The rule stays in the guide.

## Capabilities

### New Capabilities
- `art/props`

## Impact

- Fewer shader variants in the scene (one low-poly shader instead of foliage, toon, sheet metal and salvage), same mesh counts plus two heaps per junkyard.
