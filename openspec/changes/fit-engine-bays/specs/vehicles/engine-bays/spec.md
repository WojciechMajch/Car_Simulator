## ADDED Requirements

### Requirement: Engines fit their bay

Every car with a hood SHALL have an engine bay box. Every engine type the car takes SHALL lie inside that box, stand on its floor, fill a fair part of it and stay below the closed hood.

#### Scenario: Closing the hood
- **WHEN** any allowed engine is in the car and the hood is closed
- **THEN** no part of the engine reaches the hood, fenders, grille or firewall

#### Scenario: Against the firewall, on the centre line
- **WHEN** any allowed engine is in the car
- **THEN** its back is at most 2 cm in front of the firewall without touching it, and a V6 or V8 has its crankshaft within 1 cm of the car's centre line
