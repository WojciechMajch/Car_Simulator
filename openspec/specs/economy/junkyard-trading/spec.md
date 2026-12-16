# economy/junkyard-trading Specification

## Purpose
Junkyards where players buy and sell cars, parts and scrap: site, zones, bays, prices and transactions.

## Requirements

### Requirement: The junkyard stands beside the highway

The junkyard model SHALL be placed on a flattened site from `data/island_layout.json` beside Route 9 near the spawn, with collision for its floor, walls and office, and its gate facing the highway.

#### Scenario: Driving in
- **WHEN** the player drives from the highway through the gate
- **THEN** the car rolls onto the yard floor without a step or gap

### Requirement: Display bays hold old cars for sale

The four bays formed by the two white lines on each side of the driveway SHALL each hold at most one car for sale. Empty bays SHALL be refilled with a random car from the catalog after a delay. A car for sale SHALL show its name and price and SHALL not be enterable.

#### Scenario: Yard at game start
- **WHEN** the game starts
- **THEN** each of the four bays holds a car owned by the junkyard with a price tag

### Requirement: Cars are bought from the bays

Pressing F at a car for sale SHALL buy it when the player can afford it and the transaction zone is clear: the price is deducted, the car becomes the player's, leaves its bay and is placed in the transaction zone.

#### Scenario: Buying a car
- **WHEN** the player has enough money and presses F at a car for sale
- **THEN** the car is in the transaction zone, owned by the player, and enterable

#### Scenario: Buying without money
- **WHEN** the player cannot afford the car
- **THEN** nothing changes and "Not enough money" is shown

### Requirement: Cars are sold in the transaction zone

The car the player owns and parked inside the red-outlined transaction zone SHALL be offered for sale at the counter. Selling SHALL pay the catalog sell price, make the junkyard the owner and move the car into a free display bay at its resale price, or scrap it when no bay is free. The sale SHALL be refused while the car is occupied, moving, towed or has items in its trunk.

#### Scenario: Selling a car
- **WHEN** the player parks their car in the zone, gets out and sells it at the counter
- **THEN** the money is added and the car stands in a display bay for sale

### Requirement: Parts and items are traded at the counter

The counter SHALL sell the catalog's engine parts into the player's inventory and buy any inventory item with a sell price, including metal scrap.

#### Scenario: Selling scrap
- **WHEN** the player sells a Metal Scrap from their inventory
- **THEN** the slot is empty and the balance increases by the scrap price

#### Scenario: Buying a part with a full inventory
- **WHEN** the inventory has no free slot
- **THEN** no money is taken and "Inventory full" is shown
