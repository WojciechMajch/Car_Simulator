## ADDED Requirements

### Requirement: Vehicles have engine part slots

Every vehicle SHALL have the engine part slots of its model's layout (default: battery, spark plugs, ignition coils, fuel injectors, air filter, oil filter, radiator, ignition cable, pistons), each either fitted with a condition from 0 to 100 % or missing.

#### Scenario: A new car
- **WHEN** a vehicle enters the world
- **THEN** it has a parts state with every slot of its layout

### Requirement: Intact parts change nothing

With every part fitted and in good condition the engine SHALL start, and power and fuel use SHALL be exactly as without the parts system.

#### Scenario: Driving an intact car
- **WHEN** all parts are fitted at 100 %
- **THEN** the power factor and fuel factor are 1.0 and the engine starts

### Requirement: Parts are removed and installed at the open hood

With the hood (or, on cars without one, the service point at the front) open and the engine off, the player SHALL remove the aimed part or install the held matching part by holding F, with a progress bar. A removed part keeps its condition. Work SHALL be refused with the engine running, the hood closed, on someone else's car, with the wrong item, into an occupied slot, or without inventory room.

#### Scenario: Swapping spark plugs
- **WHEN** the player aims at the spark plugs at an open hood and holds F
- **THEN** after the bar fills the spark plug is in their inventory with its condition and the slot shows MISSING

#### Scenario: Engine running
- **WHEN** the player holds F on a slot while the engine runs
- **THEN** nothing changes and they are told to turn the engine off

### Requirement: Parts are only reachable with the hood open

While the hood (or service point) is closed, part slots SHALL offer nothing: no aiming, highlight, ghost, hold prompt or parts panel, and F SHALL keep its usual use. Closing the hood during an install or removal SHALL cancel it without changes.

#### Scenario: Closing mid-way
- **WHEN** the player closes the hood while the removal bar fills
- **THEN** the removal stops and the part stays in the car
