class_name VehicleStats
extends Resource
## Chassis configuration for one vehicle, read by `carscript.gd`.
##
## Everything in here is a property of the body - how heavy it is, how hard it
## turns and brakes, how much air it pushes - so two vehicles differ by their
## data rather than by their code. There is still exactly one controller and one
## physics body per car.
##
## Engine and gearbox numbers are deliberately not here. Idle, redline, the
## torque shape, the gear ratios and the final drive stay on `CarEngine` and
## `Transmission`, which are nodes of `drivetrain.tscn`, so an engine can later
## be moved to another vehicle without touching its chassis. Swapping engines is
## not implemented yet.

@export var vehicle_name: String = "Sedan"

@export_group("Mass")
## Body mass in kg. Every force in the controller is divided by it, so this one
## number decides how a given drivetrain force feels.
@export var mass: float = 1200.0

@export_group("Steering")
## Yaw torque per rad/s of yaw-rate error, in N*m per (rad/s).
## The controller has no steering wheels yet: it turns the body toward a target
## yaw rate, so steering authority is a rate rather than a wheel angle.
@export var steering_force: float = 20000.0
## Yaw rate the car holds at full lock, in rad/s. 1.2 is about 69 deg/s.
@export var max_steering_yaw_rate: float = 1.2
## Speed at which full lock is available, in m/s. Below it steering fades out,
## so the car cannot pivot on the spot.
@export var steering_full_yaw_speed: float = 6.0
## Lateral velocity damping in 1/s. Stands in for tyre grip until the
## VehicleBody3D migration supplies real wheels.
@export var lateral_grip: float = 3.0

@export_group("Braking")
## Brake force at full input, in N.
@export var brake_force: float = 9000.0

@export_group("Resistance")
## Rolling resistance as a fraction of the car's weight.
@export var rolling_resistance_coefficient: float = 0.015
## Aerodynamic drag coefficient, dimensionless.
@export var drag_coefficient: float = 0.30
## Frontal area in square metres.
@export var frontal_area: float = 1.5
## Below this speed rolling resistance fades out, so it cannot push a
## stationary car backwards or make it oscillate around zero.
@export var rolling_epsilon: float = 0.1

@export_group("Suspension")
## Carried for the VehicleBody3D migration: the controller is a flat
## RigidBody3D with no suspension, so none of these four values changes how it
## drives yet. They are exported now so a chassis file is complete when real
## wheels arrive.
## Spring rate per corner, in N/m.
@export var suspension_spring_stiffness: float = 30000.0
## Damping per corner, in N*s/m.
@export var suspension_damping: float = 3000.0
## Uncompressed spring length, in m.
@export var suspension_rest_length: float = 0.35
## Maximum wheel travel from rest length, in m.
@export var suspension_max_travel: float = 0.25
