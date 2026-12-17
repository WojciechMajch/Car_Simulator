## ADDED Requirements

### Requirement: Selling any amount of an item

At the counter the player SHALL be able to choose how many of an item to sell, from 1 up to the total held over all stacks. The yard SHALL refuse to buy more than the player holds.

#### Scenario: Part of a stack
- **WHEN** the player holds 24 Metal Scrap and sells 7
- **THEN** 17 remain and the player is paid for 7

### Requirement: Prices are shown before a sale

Before any item sale the panel SHALL show the amount, the price per item and the total, and SHALL change nothing until the player confirms. Cancelling or closing the panel SHALL drop the sale.

#### Scenario: Confirming
- **WHEN** the player asks to sell 7 Metal Scrap at Dry Wash Salvage
- **THEN** the panel asks "Sell 7 × Metal Scrap at $35 each = $245?" and the money arrives only after Confirm

### Requirement: Selling all scrap at once

The panel SHALL offer "Sell all scrap" with the count and value of all scrap held, priced with the yard's scrap multiplier, and SHALL disable it when the player has no scrap.

#### Scenario: Different yards
- **WHEN** the player sells all of 22 Metal Scrap at Dry Wash Salvage, Route 9 Auto Wreckers and Ridge Pass Junk
- **THEN** they receive $770, $550 and $462
