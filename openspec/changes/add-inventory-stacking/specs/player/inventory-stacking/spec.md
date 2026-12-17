## ADDED Requirements

### Requirement: Items stack up to their stack size

Each item SHALL define how many fit in one slot. Adding an item SHALL fill existing stacks of it first, then empty slots, and SHALL be refused whole when it does not fit.

#### Scenario: Picking up scrap
- **WHEN** the player holds 4 Metal Scrap and picks up another
- **THEN** the stack shows 5 and no new slot is used

#### Scenario: Full inventory
- **WHEN** every slot is taken and the scrap stack holds 20
- **THEN** more scrap is refused with "Inventory full"

### Requirement: Stacks can be split, merged and partly removed

The player SHALL be able to split a stack into an empty slot, merge stacks of the same item (overflow stays behind) and take part of a stack away; an emptied slot becomes free.

#### Scenario: Splitting in the trunk
- **WHEN** the player right-drags a stack of 9 onto an empty trunk slot
- **THEN** 5 move to the trunk and 4 stay

### Requirement: Slots show their count

The hotbar and the trunk panel SHALL show the count of every stack larger than one.

#### Scenario: Hotbar
- **WHEN** a slot holds 14 Metal Scrap
- **THEN** the slot shows "x14"
