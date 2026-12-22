# Design

- **Pads after roads.** Roads are carved after the pads and used to leave pads beside them uneven. `_restore_pads()` levels them again at the height of the nearest road, except on the road's bed.
- **Junctions.** The highway is carved first and its bed wins, so a lesser road cannot cut into it.
- **Road ribbons.** Strips are computed on worker threads with the height lookup written in place. Calls into the shared height field made the threads wait for each other (9.0 s, now about 1.2 s).
- **Idle vehicles.** Four yards mean 25 vehicles, each costing about 0.25 ms per physics tick. An empty, still vehicle with its engine off and no player or moving vehicle within 22 m is disabled as a static body. The vehicle scripts are unchanged.
- **Plants.** 70 % of each layer grows near roads and sites, where it is seen.
