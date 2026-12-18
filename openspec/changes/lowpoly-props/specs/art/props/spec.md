## ADDED Requirements

### Requirement: Props in the low-poly style

All procedural world meshes (vegetation, rocks, props, POIs, junkyards) SHALL use the shared low-poly shader, with flat shading and colours from the palette. Rust SHALL only appear as whole faces in the rust colours.

#### Scenario: A free colour in old code
- **WHEN** a script asks `IslandMaterials.prop()` for a colour outside the palette
- **THEN** the faces are drawn in the nearest palette colour

#### Scenario: Corrugated walls
- **WHEN** a junkyard wall is drawn with rust in its vertex alpha
- **THEN** rust shows as patches about a metre wide, not stripes per rib

### Requirement: Junkyard scrap heaps

Each junkyard SHALL have faceted scrap heaps with wrecks and parts sticking out, which the player cannot drive through, outside the yard's clear zones.

#### Scenario: Layout check
- **WHEN** the junkyard test checks the layout
- **THEN** no heap blocks a gate, a bay or the vendor
