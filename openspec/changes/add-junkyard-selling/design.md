# Design

- The panel only asks and confirms; `confirm()` calls `Junkyard.sell_items` / `sell_all_scrap`, which check the inventory again, so a stale request cannot sell more than is held. In multiplayer these calls are what a peer would send to the authority (peer id → wallet and inventory).
- `request_sell` clamps the amount to what is held. `pending_total()` is the quote at confirm time.
- Partial sales take from the smallest stacks first so full stacks stay together.
- The chosen amounts are kept per item while the panel is rebuilt (money or inventory changes rebuild it).
