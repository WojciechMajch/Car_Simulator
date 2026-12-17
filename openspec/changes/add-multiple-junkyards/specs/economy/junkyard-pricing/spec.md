## ADDED Requirements

### Requirement: Junkyards can scale prices

A junkyard MAY have a pricing resource with multipliers for item buy prices, item sell prices, scrap sell prices, car prices and what it pays for cars. Every price the yard charges, pays or shows SHALL be the base price times the matching multiplier, rounded. A yard without one uses base prices.

#### Scenario: Selling scrap at different yards
- **WHEN** the player sells one Metal Scrap (base $25) at Dry Wash Salvage (×1.4), Route 9 Auto Wreckers (×1.0) and Ridge Pass Junk (×0.85)
- **THEN** they receive $35, $25 and $21

#### Scenario: Shopping for a car
- **WHEN** the same car model is on display at Ridge Pass Junk (cars ×0.8) and Route 9 Auto Wreckers (cars ×1.1)
- **THEN** it costs less at Ridge Pass Junk
