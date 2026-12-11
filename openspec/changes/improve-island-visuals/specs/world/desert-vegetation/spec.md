## MODIFIED Requirements

### Requirement: Sparse vegetation is instanced, not placed by hand

The scene SHALL scatter vegetation and rocks over the island using `MultiMeshInstance3D`, with exported counts. Shapes SHALL be chunky low-poly meshes built in the project: grass as tufts of blades, trees with a trunk and a crown (pines, round trees, palms), cacti, bushes and angular rocks. The species SHALL follow the island zones.

#### Scenario: Crossing the island
- **WHEN** the car drives through the zones
- **THEN** it passes zone-typical plants and angular rocks, none of them spheres

#### Scenario: Crossing the desert
- **WHEN** the car drives the desert zone
- **THEN** it passes cacti, dry grass tufts, bushes and angular rocks that were not placed in the scene by hand

#### Scenario: Density
- **WHEN** the car looks across the desert or steppe
- **THEN** the ground is mostly open, with plants in loose patches; only the forest zone is dense

## ADDED Requirements

### Requirement: Grass moves in the wind

Grass tufts SHALL sway with a wind animation done in the vertex shader, strongest at the tips, and SHALL show a colour gradient from a darker root to a lighter tip.

#### Scenario: Standing still in a meadow
- **WHEN** the car stops in grass
- **THEN** the tufts sway gently and continuously while the car stands still

### Requirement: Scatter is culled by distance

Scattered vegetation and rocks SHALL be grouped into cells of about `250 m`, each drawn only within an exported visibility distance per layer (grass nearest, trees and boulders farthest). Grass SHALL shrink out near its range end instead of popping.

#### Scenario: Looking across the island
- **WHEN** the car looks across the basin
- **THEN** grass is drawn only near the car, trees and boulders further out, and the frame rate does not drop compared with before the change

#### Scenario: Roads stay clear
- **WHEN** a road passes through a scatter cell
- **THEN** no vegetation or rock stands on the road surface

### Requirement: Boulder collision is unchanged

The solid boulders SHALL keep their previous placement and collision; only their drawn shape changes.

#### Scenario: Hitting a boulder
- **WHEN** the car drives into a boulder
- **THEN** it is stopped as before

### Requirement: Varied, moving vegetation and small details

Trees, bushes, shrubs and cacti SHALL sway slightly in the wind with a phase that varies by position. Grass, trees and bushes SHALL carry per-instance colour variation in their MultiMesh. Flower patches on meadows, tree stumps and fallen logs SHALL be scattered as MultiMesh in cells with a visibility range.

#### Scenario: Wind
- **WHEN** the player watches a stand of trees
- **THEN** the trees move gently and not all in step

#### Scenario: Variation
- **WHEN** the player looks over a forest or meadow
- **THEN** neighbouring trees and grass tufts differ slightly in colour

#### Scenario: Meadow details
- **WHEN** the player drives across the steppe or a forest clearing
- **THEN** small patches of coloured flowers and the odd stump or fallen log appear
