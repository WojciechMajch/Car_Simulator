class_name VehicleStats
extends Resource
## Chassis and handling configuration for a vehicle. Engine output and gear
## ratios live in its EngineSpecs resource.

@export var vehicle_name: String = "Sedan"
## Number of item slots in this vehicle's trunk.
@export_range(4, 12, 1) var trunk_slots: int = 6
## Maximum fuel carried by the vehicle, in litres.
@export_range(45.0, 70.0, 1.0, "suffix:L") var fuel_capacity_liters: float = 55.0
## Fuel in the tank when the vehicle is created, in litres.
@export_range(0.0, 70.0, 0.5, "suffix:L") var initial_fuel_liters: float = 30.0

@export_group("Mass")
## Body mass in kg.
@export_range(100.0, 10000.0, 1.0, "or_greater") var mass: float = 1200.0
## Static fraction of vehicle weight supported by the front axle.
@export_range(0.1, 0.9) var front_weight_distribution: float = 0.53
## Height of the center of gravity above the static contact plane, in m.
@export_range(0.2, 2.0, 0.01, "suffix:m") var center_of_mass_height: float = 0.79

@export_group("Steering")
## Normal full lock. The low-speed and handbrake settings add travel to this.
@export_range(10.0, 65.0, 0.5, "degrees") var maximum_steering_angle: float = 52.0
@export_range(0.0, 20.0, 0.5, "degrees") var parking_steering_extra: float = 12.0
@export_range(0.0, 15.0, 0.5, "degrees") var handbrake_steering_extra: float = 7.0
@export_range(10.0, 360.0, 1.0, "suffix:°/s") var steering_input_speed: float = 175.0
@export_range(10.0, 360.0, 1.0, "suffix:°/s") var steering_centering_speed: float = 195.0
## Reduces initial input speed at road speeds while preserving full lock.
@export_range(0.3, 1.0) var road_steering_response: float = 0.73
## Fraction of the geometric inside/outside steering difference at parking speed.
@export_range(0.0, 1.0) var ackermann_strength: float = 0.92

## Fraction of ordinary steering lock at highway speeds.
@export_range(0.25, 1.0, 0.01) var highway_steering_lock: float = 0.49
@export_range(12.0, 45.0, 0.5, "suffix:m/s") var full_speed_steering_limit: float = 28.0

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
## Fraction of rear longitudinal grip available to locked tires at speed.
@export_range(0.0, 1.0) var drifting_handbrake_drag: float = 0.08

## Helps the tire hold a side slope while it is still within its grip budget.
@export_range(0.0, 1.0, 0.01) var cross_slope_support: float = 0.68
## Torque share directed to the loaded wheel if the other wheel is airborne.
@export_range(0.5, 1.0, 0.01) var single_contact_drive_share: float = 0.78
@export_range(0.0, 0.35, 0.01) var tire_load_sensitivity: float = 0.10

@export_group("Wheels and Brakes")
@export_range(0.15, 0.8, 0.001, "suffix:m") var wheel_radius: float = 0.402
@export_range(0.2, 8.0, 0.05, "suffix:kg·m²") var wheel_inertia: float = 1.65
@export_range(0.4, 2.0) var longitudinal_grip: float = 1.24
## Total service brake torque, split between the four wheels.
@export_range(100.0, 12000.0, 10.0, "suffix:N·m") var brake_torque: float = 4600.0
## Total brake torque applied to the rear axle with Space.
@export_range(100.0, 12000.0, 10.0, "suffix:N·m") var handbrake_torque: float = 6200.0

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
@export var suspension_spring_stiffness: float = 17000.0
## Compression damping per corner, in N*s/m.
@export var suspension_damping: float = 1680.0
## Extension damping per corner, in N*s/m.
@export var suspension_rebound: float = 1050.0
## Maximum compression-damper force as a multiple of static corner weight.
@export_range(0.5, 3.0, 0.05) var compression_damping_limit: float = 1.55
## Anti-roll bar rate per axle, in N/m of left-right compression difference.
@export_range(0.0, 30000.0, 100.0, "or_greater") var anti_roll_stiffness: float = 2800.0
## Uncompressed spring length, in m.
@export var suspension_rest_length: float = 0.35
## Maximum wheel travel from rest length, in m.
@export var suspension_max_travel: float = 0.46
