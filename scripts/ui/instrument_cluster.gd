class_name InstrumentCluster
extends Control

const PANEL_SIZE := Vector2(510, 182)
const START_ANGLE: float = 2.44
const SWEEP: float = 4.54
const LOW_FUEL: float = 0.15

var _vehicle: RigidBody3D
var _drivetrain: Drivetrain
var _fuel_tank: VehicleFuel
var _parts: VehiclePartsState
var _speed: float
var _rpm: float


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
	draw_style_box(get_theme_stylebox(&"panel", &"PanelContainer"), Rect2(Vector2.ZERO, PANEL_SIZE))

	var speed_max: float = maxf(120.0, ceilf(_drivetrain.max_speed / 40.0) * 40.0)
	var rpm_max: float = maxf(4.0, ceilf(_drivetrain.engine.redline_rpm / 1000.0))
	_dial(Vector2(102, 91), _speed, speed_max, roundi(speed_max / 40.0), "km/h")
	_dial(Vector2(408, 91), _rpm / 1000.0, rpm_max, roundi(rpm_max), "RPM ×1000",
		_drivetrain.get_rev_limit_rpm() / 1000.0)
	_center_text(str(roundi(_speed)), Vector2(102, 129), 22, _ui(&"text"))
	_center_text(str(roundi(_rpm)), Vector2(408, 129), 22, _ui(&"text"))

	_center_text("GEAR", Vector2(255, 58), 12, _ui(&"muted"))
	_center_text(_drivetrain.get_gear_name(), Vector2(255, 100), 42, _ui(&"text"))
	_center_text("LIGHT" if _drivetrain.is_light_acceleration() else "HARD", Vector2(255, 118), 12, _ui(&"muted"))
	_draw_warnings()
	_draw_fuel_level()


## Three warning lamps (engine, temperature, fuel), dim while all is well, and
## the most urgent one in words below the gear.
func _draw_warnings() -> void:
	var engine: StringName = &""
	var heat: StringName = &""
	var fuel: StringName = &""
	var status: String = "" if _drivetrain.is_engine_running() else "ENGINE OFF"
	if _fuel_tank != null and _fuel_tank.capacity_liters > 0.0:
		if not _fuel_tank.has_fuel():
			fuel = &"error"
			status = "OUT OF FUEL"
		elif _fuel_tank.fuel_liters <= _fuel_tank.capacity_liters * LOW_FUEL:
			fuel = &"warning"
			status = "LOW FUEL" if status.is_empty() else status
	if is_instance_valid(_parts) and _parts.temperature >= VehiclePartsState.HOT_TEMP:
		var critical: bool = _parts.temperature >= VehiclePartsState.OVERHEAT_TEMP or _parts.is_overheated()
		heat = &"error" if critical else &"warning"
		status = ("OVERHEATED %d°C" if critical else "HOT %d°C") % roundi(_parts.temperature)
	match _vehicle.get_damage_stage() if _vehicle.has_method("get_damage_stage") else 1:
		VehicleDamage.Stage.MODERATE:
			engine = &"warning"
			status = "ENGINE DAMAGE" if fuel != &"error" and heat != &"error" else status
		VehicleDamage.Stage.CRITICAL:
			engine = &"error"
			status = "CRITICAL DAMAGE" if fuel != &"error" else status
		VehicleDamage.Stage.DESTROYED:
			engine = &"error"
			status = "VEHICLE DESTROYED" if fuel != &"error" else status
	_draw_engine_icon(Vector2(221, 26), _lamp(engine))
	_draw_heat_icon(Vector2(255, 26), _lamp(heat))
	_draw_fuel_icon(Vector2(289, 26), _lamp(fuel))
	_center_text(status, Vector2(255, 138), 12, _ui(&"text"))


## Lamp colour: dim when off, blinking when it is an error.
func _lamp(level: StringName) -> Color:
	if level.is_empty():
		return Color(_ui(&"muted"), 0.3)
	var color: Color = _ui(level)
	return color.darkened(0.45) if level == &"error" and fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.3 else color


func _draw_engine_icon(at: Vector2, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(-8, -4), at + Vector2(-4, -4), at + Vector2(-4, -6), at + Vector2(5, -6),
		at + Vector2(5, -3), at + Vector2(8, -3), at + Vector2(8, 7), at + Vector2(-4, 7), at + Vector2(-8, 4)]), color)
	draw_rect(Rect2(at + Vector2(-3, -10), Vector2(7, 2)), color)
	draw_rect(Rect2(at + Vector2(-0.5, -8), Vector2(2, 2)), color)
	draw_rect(Rect2(at + Vector2(-11, -3), Vector2(2, 7)), color)
	draw_rect(Rect2(at + Vector2(9, -1), Vector2(2, 6)), color)


## Thermometer over wavy coolant lines.
func _draw_heat_icon(at: Vector2, color: Color) -> void:
	draw_line(at + Vector2(-1, -10), at + Vector2(-1, 3), color, 3.0, true)
	draw_circle(at + Vector2(-1, 3), 4, color, true, -1.0, true)
	for step in 3:
		draw_line(at + Vector2(3, -9 + step * 4), at + Vector2(7, -9 + step * 4), color, 1.5, true)
	draw_polyline(PackedVector2Array([at + Vector2(-11, 9), at + Vector2(-6, 7), at + Vector2(-1, 9),
		at + Vector2(4, 7), at + Vector2(9, 9)]), color, 1.5, true)


## Fuel pump with its hose.
func _draw_fuel_icon(at: Vector2, color: Color) -> void:
	draw_rect(Rect2(at + Vector2(-7, -10), Vector2(10, 4)), color)
	draw_rect(Rect2(at + Vector2(-7, -6), Vector2(2, 5)), color)
	draw_rect(Rect2(at + Vector2(1, -6), Vector2(2, 5)), color)
	draw_rect(Rect2(at + Vector2(-7, -1), Vector2(10, 9)), color)
	draw_rect(Rect2(at + Vector2(-9, 8), Vector2(14, 2)), color)
	draw_polyline(PackedVector2Array([at + Vector2(3, 0), at + Vector2(6, 0), at + Vector2(6, 6), at + Vector2(9, 6),
		at + Vector2(9, -5), at + Vector2(5, -9)]), color, 1.5, true)


func _draw_fuel_level() -> void:
	if _fuel_tank == null or _fuel_tank.capacity_liters <= 0.0:
		_center_text("FUEL --", Vector2(255, 157), 12, _ui(&"muted"))
		return
	var fraction: float = clampf(_fuel_tank.fuel_liters / _fuel_tank.capacity_liters, 0.0, 1.0)
	var color: Color = _ui(&"good")
	if fraction <= LOW_FUEL:
		color = _ui(&"warning")
	_center_text("%.1f / %.0f L" % [_fuel_tank.fuel_liters, _fuel_tank.capacity_liters], Vector2(255, 157), 12, _ui(&"muted"))
	var bar := Rect2(Vector2(197, 163), Vector2(116, 6))
	draw_rect(bar, Color(_ui(&"rim"), 0.25))
	draw_rect(Rect2(bar.position + Vector2.ONE, Vector2((bar.size.x - 2) * fraction, 4)), color)


func _ui(key: StringName) -> Color:
	return get_theme_color(key, &"UI")


func _dial(center: Vector2, value: float, maximum: float, divisions: int, unit: String, redline: float = -1.0) -> void:
	draw_circle(center, 82, _ui(&"rim"), true, -1.0, true)
	draw_circle(center, 79, _ui(&"dark"), true, -1.0, true)
	draw_arc(center, 69, START_ANGLE, START_ANGLE + SWEEP, 48, _ui(&"rim"), 2.0, true)
	if redline >= 0.0:
		var limit_angle: float = START_ANGLE + clampf(redline / maximum, 0.0, 1.0) * SWEEP
		draw_arc(center, 69, limit_angle, START_ANGLE + SWEEP, 20, _ui(&"error"), 3.0, true)
	for tick in range(divisions * 4 + 1):
		var fraction: float = float(tick) / float(divisions * 4)
		var direction := Vector2.from_angle(START_ANGLE + fraction * SWEEP)
		var major: bool = tick % 4 == 0
		draw_line(center + direction * 67, center + direction * (59 if major else 63), _ui(&"muted"), 1.5, true)
		if major:
			_center_text(str(roundi(maximum * fraction)), center + direction * 49 + Vector2(0, 4), 11, _ui(&"text"))

	var pointer := Vector2.from_angle(START_ANGLE + clampf(value / maximum, 0.0, 1.0) * SWEEP)
	draw_line(center - pointer * 8, center + pointer * 57, _ui(&"accent"), 3.0, true)
	draw_circle(center, 5, _ui(&"text"), true, -1.0, true)
	_center_text(unit, center + Vector2(0, 56), 11, _ui(&"muted"))


func _center_text(value: String, baseline: Vector2, font_size: int, color: Color) -> void:
	var font: Font = get_theme_default_font()
	var width: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, baseline - Vector2(width * 0.5, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
