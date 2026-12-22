# Proposal

## Why

The HUD still used its own colours and plain text prompts, prompts overlapped the hotbar, and nothing told the player which keys do what.

## What Changes

- Prompts: keycap chips centred below the crosshair, with a ring around the key while it is held. They replace the separate progress bars and no longer overlap the hotbar.
- Controls panel (bottom left): the most important keys for the current situation, in the car and on foot, read from the InputMap. H folds it (new action `toggle_controls`); the state is saved in `user://ui.cfg`.
- Hotbar: 64-unit slots with icon, number, stack count and condition bar; the selection frame glides.
- Money chip with icon and a short "+$245" / "-$500".
- Messages as stacking toasts at the top centre, one look each for info, warning and error.
- Instruments in the theme, with warning lamps for engine, temperature and fuel.
- Crosshair dot that grows on something usable.

## Capabilities

### New Capabilities
- `ui/hud`

## Impact

`scripts/ui/`, the prompt, message and hold display in `vehicle_interaction.gd`, `construction.gd`, `attachment_service.gd` and `mounted_combat.gd`, the Dashboard nodes in `island.tscn` and `main.tscn`, one input action. No game logic.
