## ADDED Requirements

### Requirement: A vendor runs the shop

Each junkyard SHALL have a worker behind the counter whose look varies per yard by seed. He SHALL idle (breathe, cross his arms, scratch his head) and turn his head to a player within about 5 m.

#### Scenario: Talking to the vendor
- **WHEN** the player on foot looks at the vendor and presses E
- **THEN** the shop panel opens and the vendor greets the player

#### Scenario: Key conflicts
- **WHEN** the player looks at the vendor while a car's hood or trunk is in range
- **THEN** E talks to the vendor and Shift+E still opens the trunk; in a car E shifts up
