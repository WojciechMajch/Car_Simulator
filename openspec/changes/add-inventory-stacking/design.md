# Design

- Counts live in a `PackedInt32Array` beside items and states; an empty slot has count 0. All existing callers that pass no count get 1, so the API stays compatible.
- Stackable items have no per-item state; when stacks merge the target's state stays. Items with state (revolver rounds, jerry can fuel) keep `max_stack = 1`.
- `try_add` is all-or-nothing so a pickup or purchase never half-happens.
- Signals: `selection_changed` only when the selected slot changes item (filled or emptied), so the equipped model is not rebuilt when a stack grows or shrinks; `slots_changed` always.
- Trunk UI: left drag = move / merge / swap, right drag = half (rounded up), shift-click = quick move.
