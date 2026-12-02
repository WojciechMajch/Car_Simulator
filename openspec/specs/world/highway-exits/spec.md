# world/highway-exits Specification

## Purpose

Defines how an exit leaves the highway: the deceleration lane that opens out of the shoulder, the ramp's width and bearing, the asphalt and paint that carry it to the district, and the guardrail opening that lets it through.

## Requirements

### Requirement: An exit opens out of the shoulder

Each exit SHALL begin with a deceleration lane that widens from a point at the outer road edge to the ramp mouth width (`7.5 m`) over `exit_taper_length` (`70 m`), so a driver can leave the through lanes before the ramp departs.

#### Scenario: Approaching an exit
- **WHEN** the car drives along the outer lane toward an exit
- **THEN** the asphalt outside the lane opens out over `70 m` into a ramp-width lane before the exit point

#### Scenario: No exit
- **WHEN** the car drives a stretch of highway with no exit on its side
- **THEN** the asphalt outside the lane edge stays a shoulder of constant width

### Requirement: The ramp runs continuously into the avenue

The asphalt of the ramp SHALL be a single surface that starts at the road edge, widens from the ramp mouth (`7.5 m`) to the avenue width (`12 m`) over `ramp_length` (`230 m`), and continues as the avenue for `avenue_length` (`200 m`), with no step or missing surface at the junction.

#### Scenario: Driving an exit
- **WHEN** the car follows an exit from the highway edge to the district
- **THEN** the surface it drives on is continuous from the edge, through the ramp, into the avenue

#### Scenario: Ramp bearing
- **WHEN** the ramp has left the highway
- **THEN** it runs at `ramp_angle_degrees` (`8°`) away from the highway for its length, and the avenue then runs parallel to it into the district

### Requirement: The guardrail opens exactly where the ramp passes

The guardrail on an exit's side SHALL be interrupted from `rail_clearance` (`6 m`) before the deceleration lane starts to `rail_clearance` (`6 m`) after the exit point, and SHALL be continuous everywhere else on that side.

#### Scenario: Guardrail gap at an exit
- **WHEN** the car reaches an exit on its side of the highway
- **THEN** the guardrail stops before the deceleration lane opens and resumes once the ramp has cleared the rail line

#### Scenario: Guardrail elsewhere
- **WHEN** the car drives any point on a side away from its exits
- **THEN** the guardrail runs continuously along that side

### Requirement: Exits are painted

The solid outer edge line SHALL be interrupted across each exit's deceleration lane so the exit reads as open, the outer edge of the deceleration lane SHALL be painted, and both edges of the ramp and avenue SHALL carry a painted edge line to their end.

#### Scenario: Painted exit mouth
- **WHEN** the car approaches an exit
- **THEN** the outer edge line stops at the deceleration lane and the lane's outer edge is painted, instead of a solid line crossing the exit

#### Scenario: Painted ramp
- **WHEN** the car drives the ramp and avenue
- **THEN** a painted edge line runs along both sides of the surface it is on

### Requirement: The district sits along its avenue

Buildings at an exit SHALL be placed in rows that step outward from the avenue on the ramp's bearing, spread along the avenue, so the district flanks the avenue instead of the highway edge.

#### Scenario: Arriving at a district
- **WHEN** the car reaches the end of the avenue
- **THEN** buildings line both sides of the avenue it arrived on, set back from the asphalt

#### Scenario: Urban and suburban
- **WHEN** an exit leads to an urban district
- **THEN** it shows tall, large buildings without pitched roofs; a suburban exit shows low houses with pitched roofs
