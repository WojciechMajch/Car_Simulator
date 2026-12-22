# Proposal

## Why

Every UI script brings its own colours, borders and font sizes, so the UI looks inconsistent and does not match the low-poly desert.

## What Changes

- `resources/ui/game_theme.tres`: one theme for panels, buttons, labels, sliders, progress bars, scroll bars, tabs, fields and tooltips, set project-wide (`gui/theme/custom`). Generated from `ArtPalette` by `tools/build_ui_theme.gd`.
- "UI" section in `docs/ART_STYLE.md`: colours, spacing, radii, font and icon sizes, type variations.
- `tools/render_ui_preview.gd`: mockup of the target look, `docs/art/ui_preview.png` and one picture per supported resolution in `docs/art/ui/`.

Existing UI scripts keep their own styles until the HUD (phase 1) and the menus (phase 2) move over. Controls without own styles already show the theme.

## Capabilities

### New Capabilities
- `ui/style`

## Impact

`project.godot` (one setting), `docs/ART_STYLE.md`, new files. No game logic.
