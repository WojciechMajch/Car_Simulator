## MODIFIED Requirements

### Requirement: The palette stays dusty

The island atmosphere SHALL use a stylized, warm and saturated grade: colour saturation above `1.0`, contrast slightly above `1.0`, a warm sun, and shadows tinted blue/violet by the ambient light instead of going black. Realism is not a goal. Scenes that do not use the island environment resource keep their previous grade.

#### Scenario: Sunlit ground
- **WHEN** the car drives in the sun on the island
- **THEN** sand, grass and rock read as warm, clearly separated colours rather than washed-out or photographic

#### Scenario: Sandstone cliffs
- **WHEN** the car looks at a lit mesa face
- **THEN** the rock reads as warm terracotta with clear light and shadow sides, not neon orange

#### Scenario: Shadow side
- **WHEN** the camera looks at the shadow side of a rock or tree
- **THEN** the shadow is a soft blue/violet tone, not black

### Requirement: The sky and distance are hazy

The island sky SHALL be a soft colour gradient with a warm glow around the sun and a few light clouds, and the scene SHALL fade distant terrain into a warm, sand-coloured haze (aerial perspective), never a blue one, so depth reads clearly without a hard map edge.

#### Scenario: Looking across the basin
- **WHEN** the car looks toward distant mountains
- **THEN** they fade smoothly into a sandy haze and the nearer ground stays saturated

#### Scenario: Looking down the highway
- **WHEN** the car looks along the highway
- **THEN** the far end fades into the horizon colour instead of ending at the wall

#### Scenario: Looking into a valley
- **WHEN** the car looks across a low wash
- **THEN** the far side is softly hazed while the near ground keeps its colour

#### Scenario: Looking up
- **WHEN** the camera looks at the sky
- **THEN** it shows a smooth gradient and soft clouds, not a flat colour

## ADDED Requirements

### Requirement: The island environment is a resource

The island's sky, ambient light, tonemapping, ambient occlusion, global illumination, glow, fog and grade SHALL be defined in an environment resource under `resources/`, which the scene uses instead of building one in code. Ambient occlusion SHALL be on; global illumination SHALL be switchable off in that resource without code changes.

#### Scenario: Turning GI off
- **WHEN** SDFGI is disabled in the environment resource
- **THEN** the island still loads and is lit, only without bounce light

### Requirement: Shadows stay sharp near the car

The sun SHALL sit at about `30°` elevation with shadows on and a shadow distance of about `300 m`, and the project SHALL use a `4096` directional shadow map and 4x MSAA in 3D.

#### Scenario: Driving past scenery
- **WHEN** the car passes rocks, trees and props
- **THEN** their shadows are crisp and the car casts a clear shadow on the road

### Requirement: Hot, dusty air

The island SHALL show heat shimmer that makes distant ground near the horizon waver, and dust motes and faint sand clouds that drift with the wind around the camera. Both SHALL be visual only, switchable separately, and off in the editor.

#### Scenario: Looking down a long straight
- **WHEN** the player looks along the highway toward the horizon
- **THEN** the far ground wavers slightly while the near road stays sharp

#### Scenario: Switching it off
- **WHEN** heat shimmer or dust is turned off on the island world
- **THEN** that effect disappears and nothing else changes

#### Scenario: Standing still
- **WHEN** the player stands still in the open
- **THEN** specks of dust and thin veils of sand drift past with the wind
