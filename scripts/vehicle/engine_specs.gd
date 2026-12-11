class_name EngineSpecs
extends Resource
## Engine and gearbox configuration for one vehicle, applied to the Drivetrain's
## `CarEngine` and `Transmission` nodes when the car enters the tree.
##
## Everything an engine and its gearbox produce lives here: engine speed limits,
## the rev response rates, the limiter band, over-rev braking, engine braking,
## stalling, the gear ratios and the shift rules. A different engine is therefore
## another `.tres`, and moving one to another vehicle is assigning it there.
##
## This resource is deliberately separate from `VehicleStats`, which holds the
## chassis. Swapping engines swaps this file and leaves the body alone; swapping
## a body swaps `VehicleStats` and leaves the engine alone. Clutch behaviour and
## wheel geometry are configured separately by the driveline and chassis.

@export var engine_name: String = "Inline 6, 6-speed"

@export_group("Output")
## Legacy first-gear wheel force, in N. Used when explicit engine torque is zero.
@export var max_engine_force: float = 5400.0
## Peak torque before gear compensation, in N*m. Zero uses the legacy force setting.
@export_range(0.0, 1200.0, 1.0, "suffix:N·m") var peak_engine_torque: float = 0.0
## Maximum engine power, in kW. Zero leaves output governed by the torque curve.
@export_range(0.0, 650.0, 1.0, "suffix:kW") var max_engine_power_kw: float = 0.0
@export_range(30.0, 450.0, 1.0, "suffix:km/h") var max_speed: float = 240.0

@export_group("Engine Speed")
## Speed the engine holds at closed throttle, in RPM.
@export var idle_rpm: float = 900.0
## Speed the limiter protects, in RPM.
@export var redline_rpm: float = 6500.0
## Highest engine speed light acceleration may reach, in RPM.
@export var light_acceleration_rpm: float = 3200.0

@export_group("Response")
## Convergence rate while the engine free-revs, in 1/s.
@export var rpm_response: float = 3.0
## Convergence rate while engine speed falls toward a lower target, in 1/s.
@export var rpm_fall_response: float = 8.0
## Convergence rate while the clutch ties the engine to the wheels, in 1/s.
@export var coupled_rpm_response: float = 12.0

@export_group("Limiter and Engine Braking")
## How far below the redline the hard-mode limiter fires, in RPM.
@export var limiter_band_rpm: float = 50.0
## Braking torque per RPM the governing speed exceeds the redline, in N*m per RPM.
@export var over_rev_braking_torque_per_rpm: float = 0.05
## Closed-throttle drag torque at the redline, in N*m.
@export var engine_braking_torque_at_redline: float = 80.0

@export_group("Stalling")
## Engine speed the engine's own torque can hold against an engaged clutch at
## full throttle, in RPM.
@export var throttle_support_rpm: float = 1500.0
## Engine speed below which a coupled engine counts as stalled, in RPM.
@export var stall_rpm: float = 900.0
## How long engine speed must stay below `stall_rpm` before the engine stalls, in s.
@export var stall_duration: float = 0.25

@export_group("Gearbox")
## Reverse, neutral (0.0), then the forward gears in order. The transmission
## derives the gear map from these values, so an extra entry is an extra gear.
@export var gear_ratios: Array[float] = [-3.2, 0.0, 4.89, 2.93, 1.91, 1.42, 1.13, 0.96]
@export var final_drive: float = 3.9
## A shift is accepted only while clutch engagement is at or below this value.
@export var shift_clutch_threshold: float = 0.15
## How long a gear change takes, in s.
@export var shift_time: float = 0.25
## Reverse is rejected above this forward speed, and a forward gear above this
## while rolling backwards, in m/s.
@export var reverse_shift_speed_limit: float = 1.0
