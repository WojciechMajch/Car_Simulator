# economy/money Specification

## Purpose
Added by the junkyard trading change (2026-12-16).

## Requirements

### Requirement: The player has a money balance

Each player SHALL have a wallet with a non-negative integer balance, owned by the player's equipment next to the inventory, supporting adding money and spending money.

#### Scenario: Earning money
- **WHEN** money is added to the wallet
- **THEN** the balance increases by that amount and listeners are notified

#### Scenario: Spending with enough money
- **WHEN** a purchase costs no more than the balance
- **THEN** the balance decreases by the cost and the purchase goes ahead

#### Scenario: Not enough money
- **WHEN** a purchase costs more than the balance
- **THEN** the balance is unchanged, nothing is transferred and the player is told they cannot afford it

### Requirement: The balance is shown

The HUD SHALL show the current balance at all times, on foot and while driving, and update it whenever it changes.

#### Scenario: Balance after a sale
- **WHEN** the player sells something
- **THEN** the displayed balance shows the new amount in the same frame
