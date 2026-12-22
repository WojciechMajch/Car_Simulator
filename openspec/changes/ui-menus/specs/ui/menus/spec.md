## ADDED Requirements

### Requirement: Closing menus

Esc SHALL close an open menu and SHALL NOT quit the game while one is open. A closing menu SHALL accept no more clicks.

#### Scenario: Trunk open
- **WHEN** the player presses Esc with the trunk open
- **THEN** the trunk closes and the game keeps running

#### Scenario: Sale waiting
- **WHEN** the player presses Esc while the shop asks for confirmation
- **THEN** only the question closes and nothing is sold

### Requirement: Dragging items

While an item is dragged, it SHALL follow the cursor with the amount that moves, and the slot under the cursor SHALL be highlighted.

#### Scenario: Splitting a stack
- **WHEN** the player drags a stack of 9 with the right button
- **THEN** the preview shows 5

### Requirement: Shop

The shop SHALL offer the tabs "Buy" and "Sell" with cards showing icon, price and condition. Item sales SHALL ask for confirmation with the amount and total.

#### Scenario: Choosing an amount
- **WHEN** the player moves the slider in the dialog
- **THEN** the total follows and nothing is sold until they confirm
