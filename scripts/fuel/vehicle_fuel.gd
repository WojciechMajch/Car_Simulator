class_name VehicleFuel
extends Marker3D
## Per-vehicle fuel state and tank fill point.

const GROUP: StringName = &"vehicle_fuel_tanks"

@export_group("Consumption")
## Fuel burned per hour at idle, in L/h.
@export_range(0.0, 5.0, 0.01, "suffix:L/h") var idle_burn_liters_per_hour: float = 0.5
## Fuel burned per hour at the engine's redline, in L/h.
@export_range(1.0, 200.0, 1.0, "suffix:L/h") var redline_burn_liters_per_hour: float = 120.0
## Curvature of the burn increase between idle and redline.
@export_range(1.0, 4.0, 0.1) var rpm_burn_exponent: float = 1.0

const SECONDS_PER_HOUR: float = 3600.0

var capacity_liters: float = 55.0
var fuel_liters: float = 30.0
var _drivetrain: Drivetrain


func _ready() -> void:
	add_to_group(GROUP)
	var vehicle: Node = get_parent()
	var stats: VehicleStats = vehicle.get("stats") as VehicleStats
	if stats != null:
		capacity_liters = stats.fuel_capacity_liters
		fuel_liters = clampf(stats.initial_fuel_liters, 0.0, capacity_liters)
	_drivetrain = vehicle.get("drivetrain") as Drivetrain


func _physics_process(delta: float) -> void:
	if _drivetrain == null or _drivetrain.engine == null or not _drivetrain.is_engine_running():
		return
	if fuel_liters <= 0.0:
		fuel_liters = 0.0
		_drivetrain.engine.set_running(false)
		return
	var engine: CarEngine = _drivetrain.engine
	var rpm_range: float = maxf(engine.redline_rpm - engine.idle_rpm, 1.0)
	var rpm_fraction: float = clampf((engine.get_rpm() - engine.idle_rpm) / rpm_range, 0.0, 1.0)
	var burn_curve: float = pow(rpm_fraction, rpm_burn_exponent)
	var burn_rate_liters_per_hour: float = lerpf(
		idle_burn_liters_per_hour, redline_burn_liters_per_hour, burn_curve
	)
	if _drivetrain.modifiers != null:
		burn_rate_liters_per_hour *= _drivetrain.modifiers.get_fuel_factor()
	fuel_liters = maxf(0.0, fuel_liters - burn_rate_liters_per_hour * delta / SECONDS_PER_HOUR)


func accept_fuel(amount_liters: float) -> float:
	var accepted: float = minf(maxf(amount_liters, 0.0), capacity_liters - fuel_liters)
	fuel_liters += accepted
	return accepted


func has_fuel() -> bool:
	return fuel_liters > 0.0
