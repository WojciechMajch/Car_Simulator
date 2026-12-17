class_name InstrumentCluster
extends Control

const PANEL_SIZE := Vector2(510, 182)
const START_ANGLE: float = 2.44
const SWEEP: float = 4.54
const FACE := Color("#111921")
const TRIM := Color("#566673")
const TEXT := Color("#e8f0f5")
const MUTED := Color("#a7bac8")
const NEEDLE := Color("#ff754e")

var _vehicle: RigidBody3D
var _drivetrain: Drivetrain
var _fuel_tank: VehicleFuel
var _parts: VehiclePartsState
var _speed: float
var _rpm: float
var _shell := StyleBoxFlat.new()


func show_vehicle(vehicle: Node3D) -> void:
	_vehicle = vehicle as RigidBody3D
	_drivetrain = null
	_fuel_tank = null
	_parts = null
	if _vehicle != null:
		_parts = VehiclePartsState.of(_vehicle)
		_drivetrain = _vehicle.get_node_or_null(^"Drivetrain") as Drivetrain
		_fuel_tank = _vehicle.get_node_or_null(^"FuelTank") as VehicleFuel
	visible = _drivetrain != null
	set_process(visible)
	if visible:
		_process(0.0)


func _ready() -> void:
	_shell.bg_color = Color("#19242e")
	_shell.border_color = TRIM
	_shell.set_border_width_all(2)
	_shell.set_corner_radius_all(24)
	show_vehicle(null)


func _process(_delta: float) -> void:
	if not is_instance_valid(_vehicle) or not is_instance_valid(_drivetrain):
		show_vehicle(null)
		return

	_speed = _vehicle.linear_velocity.length() * 3.6
	_rpm = _drivetrain.get_engine_rpm()
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_drivetrain):
		return

	var fit: float = minf(1.0, minf((size.x - 20.0) / PANEL_SIZE.x, size.y / PANEL_SIZE.y))
	if fit <= 0.0:
		return

	draw_set_transform(Vector2((size.x - PANEL_SIZE.x * fit) * 0.5, size.y - PANEL_SIZE.y * fit), 0.0, Vector2.ONE * fit)
	draw_style_box(_shell, Rect2(Vector2.ZERO, PANEL_SIZE))

	var speed_max: float = maxf(120.0, ceilf(_drivetrain.max_speed / 40.0) * 40.0)
	var rpm_max: float = maxf(4.0, ceilf(_drivetrain.engine.redline_rpm / 1000.0))
	_dial(Vector2(102, 91), _speed, speed_max, roundi(speed_max / 40.0), "km/h")
	_dial(Vector2(408, 91), _rpm / 1000.0, rpm_max, roundi(rpm_max), "RPM ×1000",
		_drivetrain.get_rev_limit_rpm() / 1000.0)
	_center_text(str(roundi(_speed)), Vector2(102, 129), 22, TEXT)
	_center_text(str(roundi(_rpm)), Vector2(408, 129), 22, TEXT)

	var running: bool = _drivetrain.is_engine_running()
	var engine_color := Color("#80e0a1") if running else Color("#ffb978")
	draw_circle(Vector2(255, 24), 4, engine_color, true, -1.0, true)
	_center_text("ENGINE ON" if running else "ENGINE OFF", Vector2(255, 47), 12, engine_color)
	_center_text("GEAR", Vector2(255, 74), 12, MUTED)
	_center_text(_drivetrain.get_gear_name(), Vector2(255, 121), 45, TEXT)
	var stage: int = _vehicle.get_damage_stage() if _vehicle.has_method("get_damage_stage") else 1
	var status: String = "LIGHT" if _drivetrain.is_light_acceleration() else "HARD"
	var status_color: Color = MUTED
	match stage:
		VehicleDamage.Stage.MODERATE:
			status = "ENGINE DAMAGE"
			status_color = Color("#ffc178")
		VehicleDamage.Stage.CRITICAL:
			status = "CRITICAL DAMAGE"
			status_color = Color("#ff754e")
		VehicleDamage.Stage.DESTROYED:
			status = "VEHICLE DESTROYED"
			status_color = Color("#ff754e")
	if _fuel_tank != null and not _fuel_tank.has_fuel():
		status = "OUT OF FUEL"
		status_color = Color("#ff754e")
	_center_text(status, Vector2(255, 151), 12, status_color)
	_draw_fuel_level()
	_draw_temperature_warning()


## Engine temperature, shown only once it climbs above normal.
func _draw_temperature_warning() -> void:
	if not is_instance_valid(_parts) or _parts.temperature < VehiclePartsState.HOT_TEMP:
		return
	var critical: bool = _parts.temperature >= VehiclePartsState.OVERHEAT_TEMP or _parts.is_overheated()
	var color := Color("#ff754e") if critical else Color("#ffc178")
	if critical and fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.3:
		color = color.darkened(0.45)
	# Thermometer over wavy coolant lines, top centre between the dials.
	var at := Vector2(312, 22)
	draw_line(at + Vector2(0, -10), at + Vector2(0, 6), color, 3.0, true)
	draw_circle(at + Vector2(0, 8), 4.5, color, true, -1.0, true)
	for step in 3:
		draw_line(at + Vector2(6, -8 + step * 5), at + Vector2(10, -8 + step * 5), color, 1.5, true)
	draw_polyline(PackedVector2Array([at + Vector2(-11, 15), at + Vector2(-6, 13), at + Vector2(-1, 15),
		at + Vector2(4, 13), at + Vector2(9, 15), at + Vector2(14, 13)]), color, 1.5, true)
	draw_string(get_theme_default_font(), at + Vector2(18, 6), "%d°C" % roundi(_parts.temperature),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)


func _draw_fuel_level() -> void:
	if _fuel_tank == null or _fuel_tank.capacity_liters <= 0.0:
		_center_text("FUEL --", Vector2(255, 164), 11, MUTED)
		return
	var fuel_fraction: float = clampf(_fuel_tank.fuel_liters / _fuel_tank.capacity_liters, 0.0, 1.0)
	var fuel_color: Color = Color("#80e0a1")
	if fuel_fraction <= 0.15:
		fuel_color = Color("#ff754e")
	elif fuel_fraction <= 0.35:
		fuel_color = Color("#ffc178")
	_center_text(
		"FUEL %.1f / %.0f L" % [_fuel_tank.fuel_liters, _fuel_tank.capacity_liters],
		Vector2(255, 164), 11, fuel_color
	)
	var bar := Rect2(Vector2(197, 169), Vector2(116, 5))
	draw_rect(bar, Color("#35434b"))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * fuel_fraction, bar.size.y)), fuel_color)


func _dial(center: Vector2, value: float, maximum: float, divisions: int, unit: String, redline: float = -1.0) -> void:
	draw_circle(center, 82, TRIM, true, -1.0, true)
	draw_circle(center, 79, FACE, true, -1.0, true)
	draw_arc(center, 69, START_ANGLE, START_ANGLE + SWEEP, 48, TRIM, 2.0, true)
	if redline >= 0.0:
		var limit_angle: float = START_ANGLE + clampf(redline / maximum, 0.0, 1.0) * SWEEP
		draw_arc(center, 69, limit_angle, START_ANGLE + SWEEP, 20, NEEDLE, 3.0, true)
	for tick in range(divisions * 4 + 1):
		var fraction: float = float(tick) / float(divisions * 4)
		var direction := Vector2.from_angle(START_ANGLE + fraction * SWEEP)
		var major: bool = tick % 4 == 0
		draw_line(center + direction * 67, center + direction * (59 if major else 63), MUTED, 1.5, true)
		if major:
			_center_text(str(roundi(maximum * fraction)), center + direction * 49 + Vector2(0, 4), 11, TEXT)

	var pointer := Vector2.from_angle(START_ANGLE + clampf(value / maximum, 0.0, 1.0) * SWEEP)
	draw_line(center - pointer * 8, center + pointer * 57, NEEDLE, 3.0, true)
	draw_circle(center, 5, TEXT, true, -1.0, true)
	_center_text(unit, center + Vector2(0, 56), 11, MUTED)


func _center_text(value: String, baseline: Vector2, font_size: int, color: Color) -> void:
	var font: Font = get_theme_default_font()
	var width: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, baseline - Vector2(width * 0.5, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
