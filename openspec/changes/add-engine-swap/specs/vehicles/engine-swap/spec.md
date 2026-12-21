## ADDED Requirements

### Requirement: Engines can be pulled and fitted

With the hood open, the engine off and the car standing still, the owner SHALL be able to pull the engine with a long hold. The car SHALL then have no engine and not start ("No engine"). Fitting an engine SHALL give the car that engine's model, specs, sound and part conditions. An engine type the car does not take SHALL be refused with a message naming the types that fit.

#### Scenario: Wrong engine
- **WHEN** the player tries to fit a V8 into the Passant
- **THEN** nothing changes and the message says the V8 does not fit and which engines do
