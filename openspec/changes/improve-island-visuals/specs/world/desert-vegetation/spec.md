## MODIFIED Requirements

### Requirement: Sparse vegetation is instanced, not placed by hand

The scene SHALL scatter vegetation and rocks over the island using `MultiMeshInstance3D`, with exported counts. Shapes SHALL be chunky low-poly meshes built in the project, and only dry desert species: dry grass tufts in loose clusters, thorn bushes, saguaros, barrel cacti, prickly pears, dead trees, Joshua trees, bleached stumps and logs, and angular rocks. Nothing SHALL be green; cacti are a dusty sage at most.

#### Scenario: Crossing the island
- **WHEN** the car drives through the zones
- **THEN** it passes dry, desert-typical plants and angular rocks, none of them green and none of them spheres

#### Scenario: Crossing the desert
- **WHEN** the car drives the desert
- **THEN** it passes cacti, dry grass tufts, thorn bushes and angular rocks that were not placed in the scene by hand

#### Scenario: Density
- **WHEN** the car looks across the desert
- **THEN** the ground is mostly open sand, with plants in sparse clusters

## ADDED Requirements

### Requirement: Vegetation moves in the wind

Grass tufts SHALL bend with a wind animation done in the vertex shader, strongest at the tips; trees and bushes SHALL sway slightly with a phase that varies by position. Tumbleweeds SHALL roll across level open ground with the wind and fade in and out at the ends of their path; they have no collision.

#### Scenario: Standing still
- **WHEN** the car stops in the open
- **THEN** grass and bushes move gently, not all in step, and now and then a tumbleweed rolls past

### Requirement: Scatter is culled by distance

Scattered vegetation, rocks and small props SHALL be grouped into cells of about `250 m`, each drawn only within an exported visibility distance per layer. Grass SHALL shrink out near its range end instead of popping.

#### Scenario: Looking across the island
- **WHEN** the car looks across the basin
- **THEN** grass is drawn only near the car, trees and boulders further out, and the frame rate does not drop compared with before the change

#### Scenario: Roads stay clear
- **WHEN** a road passes through a scatter cell
- **THEN** no plant, rock or prop stands on the road surface

### Requirement: Boulder collision is unchanged

The solid boulders SHALL keep their previous placement and collision; only their drawn shape changes.

#### Scenario: Hitting a boulder
- **WHEN** the car drives into a boulder
- **THEN** it is stopped as before

### Requirement: Colour variation

Grass, bushes and trees SHALL carry per-instance colour variation in their MultiMesh, within the dry palette (straw, ochre, bleached wood).

#### Scenario: Variation
- **WHEN** the player looks over a patch of scrub
- **THEN** neighbouring tufts and bushes differ slightly in colour

### Requirement: The grass surface follows the grass

The tyre-surface query for grass SHALL cover the dry-grass clusters and SHALL NOT cover any road.

#### Scenario: Driving on a road
- **WHEN** the car drives any road
- **THEN** its tyres read asphalt or dirt, never grass
