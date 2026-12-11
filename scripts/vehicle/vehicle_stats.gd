class_name VehicleStats
extends Resource
## Chassis and handling configuration for a vehicle. Engine output and gear
## ratios live in its EngineSpecs resource.

@export var vehicle_name: String = "Sedan"

@export_group("Mass")
## Body mass in kg.
@export_range(100.0, 10000.0, 1.0, "or_greater") var mass: float = 1200.0
## Static fraction of vehicle weight supported by the front axle.
@export_range(0.1, 0.9) var front_weight_distribution: float = 0.53
## Height of the center of gravity above the static contact plane, in m.
@export_range(0.2, 2.0, 0.01, "suffix:m") var center_of_mass_height: float = 0.79

@export_group("Steering")
@export_range(10.0, 65.0, 0.5, "degrees") var maximum_steering_angle: float = 52.0
@export_range(10.0, 360.0, 1.0, "suffix:°/s") var steering_input_speed: float = 155.0
@export_range(10.0, 360.0, 1.0, "suffix:°/s") var steering_centering_speed: float = 175.0

@export_group("Tires and Drift")
## Lateral force response to changes in slip angle.
@export var lateral_grip: float = 3.0
@export_range(0.1, 2.0) var front_tire_grip: float = 1.22
@export_range(0.1, 2.0) var rear_tire_grip: float = 1.20
## Fraction of lateral grip lost at very large tire slip angles.
@export_range(0.0, 0.95) var lateral_traction_loss: float = 0.65
@export_range(0.0, 1.0) var handbrake_grip_reduction: float = 0.96
## Grip loss kept by throttle and actual rear slip after handing off Space.
@export_range(0.0, 1.0) var power_slide_strength: float = 0.88
## Maximum recovery rate after releasing the handbrake, in 1/s.
@export_range(0.1, 20.0) var grip_recovery_speed: float = 2.2
## Additional steering travel and response while the rear is sliding.
@export_range(0.0, 35.0, 0.5, "degrees") var drift_steering_angle: float = 30.0
@export_range(1.0, 3.0) var drift_countersteer_rate: float = 1.9
## Helps match steering to the slide and restore grip when lifting and countersteering.
@export_range(0.0, 0.5) var drift_assist_strength: float = 0.14
## Rear longitudinal grip retained while the contact patch is sliding.
@export_range(0.0, 1.0) var drift_drive_grip: float = 0.85
## Fraction of parking handbrake force retained at high speed once sliding.
@export_range(0.0, 1.0) var drifting_handbrake_drag: float = 0.08

@export_group("Braking")
## Total service brake force and total rear handbrake force, in N.
@export var brake_force: float = 9000.0
@export var handbrake_force: float = 3000.0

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
## Spring rate per corner, in N/m.
@export var suspension_spring_stiffness: float = 30000.0
## Damping per corner, in N*s/m.
@export var suspension_damping: float = 3000.0
## Anti-roll bar rate per axle, in N/m of left-right compression difference.
@export_range(0.0, 30000.0, 100.0, "or_greater") var anti_roll_stiffness: float = 2800.0
## Uncompressed spring length, in m.
@export var suspension_rest_length: float = 0.35
## Maximum wheel travel from rest length, in m.
@export var suspension_max_travel: float = 0.25
