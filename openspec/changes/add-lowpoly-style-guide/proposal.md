# Proposal

## Why

Terrain, props and models each have their own look, so the game does not read as one world. A shared low-poly style guide, palette and material let everyone model the same way.

## What Changes

- `docs/ART_STYLE.md`: 32-colour palette with hex values and uses, plus rules for flat shading, no photo textures, polygon budgets, rust only as face colours, desert-only vegetation, water, signs, light and fog values, and a checklist.
- `ArtPalette` (`scripts/art/art_palette.gd`): the palette as constants and the single source of truth. `tools/build_palette.gd` writes `resources/art/palette.png`.
- `resources/shaders/lowpoly.gdshader` and `resources/materials/lowpoly.tres`: flat normals per triangle, colour from vertex colour or from the palette by UV, a small brightness change per face, and optional rust faces from vertex alpha.
- `tools/render_style_preview.gd`: renders `docs/art/style_preview.png`.
- `tools/measure_perf.gd`: load time and FPS of the island from three views, for before/after comparisons. Baseline on main (1280×720, vsync off): load about 9.2 s, spawn about 117 FPS, junkyard about 140 FPS, desert about 210 FPS.

Nothing in the game uses the material yet. Phases 1–3 switch sky, terrain and props over.

## Capabilities

### New Capabilities
- `art/style-guide`

## Impact

New files only.
