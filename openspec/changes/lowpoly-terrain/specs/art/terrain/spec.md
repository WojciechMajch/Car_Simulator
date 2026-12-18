## ADDED Requirements

### Requirement: Faceted terrain

The terrain SHALL be flat-shaded with one palette colour per triangle, and mountains SHALL show large planar facets. Driving surfaces (roads, camps, sites) SHALL keep their smooth heights, and the collision SHALL use the same heights as the mesh.

#### Scenario: Driving into the hills
- **WHEN** a car leaves the road onto a faceted slope
- **THEN** the wheels touch the drawn surface, with no gap or overlap
