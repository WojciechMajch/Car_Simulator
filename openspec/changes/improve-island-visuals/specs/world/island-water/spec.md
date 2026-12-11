## ADDED Requirements

### Requirement: Stylized lagoons on the coast

The island SHALL fill the natural hollows of the coast zone with stylized water at one water level: turquoise in the shallows, dark blue in the deep, a bright broken foam line where water meets ground, and gently moving ripples. The terrain and its collision SHALL NOT change; the water has no collision. No road and no camp pad SHALL lie below the water line.

#### Scenario: Looking at a lagoon
- **WHEN** the player looks at a coast lagoon
- **THEN** the water shades from turquoise at the shore to dark blue in the middle, with white foam along the shoreline

#### Scenario: Roads stay dry
- **WHEN** a lagoon is placed
- **THEN** every road and camp pad near it lies at least 0.8 m above the water

#### Scenario: Nothing grows in the water
- **WHEN** vegetation is scattered
- **THEN** no plant, flower, stump or log stands in a lagoon (boulders keep their original placement)
