## ADDED Requirements

### Requirement: The Kingsley Boulevard is a drivable car

The game SHALL have a Kingsley Boulevard that rests on its wheels, drives, steers and brakes, and has an opening hood, a 10-slot trunk and a fuel tank like the other cars.

#### Scenario: Driving
- **WHEN** a player starts the engine, engages first gear and accelerates
- **THEN** the car moves forward, turns when steered and stops when braked

#### Scenario: Closing the hood
- **WHEN** the open hood is closed
- **THEN** it returns to its original position with every allowed engine below it

### Requirement: The Kingsley Boulevard takes three engine types

The car SHALL ship with a V8 and SHALL also accept a V6 and an I6. It SHALL refuse the I3 and the I4.

#### Scenario: Engine swap
- **WHEN** the owner pulls the V8 and fits a V6
- **THEN** the car runs with the V6

### Requirement: The Kingsley Boulevard is found in the world

One Kingsley Boulevard SHALL stand parked off the road near Route 9 Auto Wreckers, and junkyards SHALL be able to display, sell and buy the model.

#### Scenario: Trading
- **WHEN** a player buys the car at a junkyard and sells it back there
- **THEN** the player owns it in between and gets less than they paid
