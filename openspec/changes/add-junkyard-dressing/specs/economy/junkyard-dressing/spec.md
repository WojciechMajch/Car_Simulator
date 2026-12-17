## ADDED Requirements

### Requirement: Junkyards look like desert junkyards

Each junkyard SHALL be dressed with corrugated sheets on its walls, a "JUNKYARD" sign with the yard's name at the gate, wreck piles, tyre stacks, a crane, a car crusher, an office shack holding the counter, a dirt floor, oil stains, loose junk and barrels.

#### Scenario: Arriving at a yard
- **WHEN** the player drives up to any junkyard
- **THEN** they see the gate sign with the yard's name and the dressed yard behind it

### Requirement: Dressing keeps the trading areas clear

Nothing with collision SHALL lie in the red zone, the drive from the gate to the red zone and the bays, the bay rows or the gate opening, and the office doorway SHALL be open.

#### Scenario: Driving a bought car out
- **WHEN** the player drives from the red zone or a bay to the gate
- **THEN** no dressing blocks the way

### Requirement: Each yard is varied by its seed

The dressing SHALL be built from the yard's variation seed: the same seed SHALL build the same yard, and different yards SHALL differ in layout.

#### Scenario: Two yards
- **WHEN** the player visits two different yards
- **THEN** the wall colours, the piles and the crane corner differ

### Requirement: Lamps light the yard at night

Each yard SHALL have lamps that are on while the sun is below the lamp threshold and off otherwise.

#### Scenario: Sun goes down
- **WHEN** the sun elevation drops below the threshold
- **THEN** the yard lamps switch on
