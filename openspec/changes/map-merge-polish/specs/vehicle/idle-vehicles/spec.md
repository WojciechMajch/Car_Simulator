## ADDED Requirements

### Requirement: Distant parked vehicles rest

An empty vehicle that stands still with its engine off SHALL stop simulating while no player or moving vehicle is within 22 m. It SHALL stay solid and visible and wake when one comes near.

#### Scenario: Returning to a parked car
- **WHEN** a player walks back to a resting car
- **THEN** it is awake before they can reach it
