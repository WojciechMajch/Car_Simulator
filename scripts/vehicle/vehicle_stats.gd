class_name VehicleStats
extends Resource
## Chassis and handling configuration for a vehicle. Engine output and gear
## ratios live in its EngineSpecs resource.

@export var vehicle_name: String = "Sedan"

@export_group("Mass")
## Body mass in kg. Every force in the controller is divided by it, so this one
## number decides how a given drivetrain force feels.
@export var mass: float = 1200.0

@export_group("Steering")
## Yaw damping above the assisted yaw-rate limit, in N*m per (rad/s).
@export var steering_force: float = 20000.0
@export var max_steering_yaw_rate: float = 1.2
## Reference speed for handbrake-induced slip, in m/s.
@export var steering_full_yaw_speed: float = 6.0
@export_range(0.1, 2.0) var steering_sensitivity: float = 1.0

@export_group("Tires and Drift")
## Lateral force response to changes in slip angle.
@export var lateral_grip: float = 3.0
@export_range(0.1, 2.0) var front_tire_grip: float = 1.06
@export_range(0.1, 2.0) var rear_tire_grip: float = 1.10
@export_range(0.0, 1.0) var handbrake_grip_reduction: float = 0.76
@export_range(0.1, 20.0) var grip_recovery_speed: float = 3.0
@export_range(0.0, 1.0) var drift_assist_strength: float = 0.7

@export_group("Braking")
## Total service brake force and total rear handbrake force, in N.
@export var brake_force: float = 9000.0
@export var handbrake_force: float = 3200.0

@export_group("Resistance")
## Rolling resistance as a fraction of the car's weight.
@export var rolling_resistance_coefficient: float = 0.015
## Aerodynamic drag coefficient, dimensionless.
@export var drag_coefficient: float = 0.30
## Frontal area in square metres.
@export var frontal_area: float = 1.5
## Minimum speed used to fade rolling resistance near a standstill.
@export var rolling_epsilon: float = 0.1

@export_group("Suspension")
## Height of the center of mass above the static contact plane, in m.
@export var center_of_mass_height: float = 0.54
## Spring rate per corner, in N/m.
@export var suspension_spring_stiffness: float = 30000.0
## Damping per corner, in N*s/m.
@export var suspension_damping: float = 3000.0
## Uncompressed spring length, in m.
@export var suspension_rest_length: float = 0.35
## Maximum wheel travel from rest length, in m.
@export var suspension_max_travel: float = 0.25
