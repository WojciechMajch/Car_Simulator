## Purpose

Defines the small details along the island's roads (surface decals and roadside markers) that make the roads look used and readable.

## ADDED Requirements

### Requirement: Roads carry dust and tyre marks

Roads SHALL show tyre marks and dust patches as decals placed deterministically along them, which do not affect physics and fade out with distance.

#### Scenario: Driving the highway
- **WHEN** the car drives the highway
- **THEN** occasional tyre marks and dust patches are visible and the car drives over them without any bump

### Requirement: Road edges are marked

Roads SHALL be lined with small reflector posts beside, never on, the driving surface, culled by distance and without collision.

#### Scenario: Shoulder
- **WHEN** the car drives along a road
- **THEN** reflector posts mark both edges at intervals and disappear with distance
