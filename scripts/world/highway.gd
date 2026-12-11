extends Node3D
## Builds the highway that runs the length of the map, the exits that leave it
## and the urban or suburban district at the end of each ramp.
##
## Everything is generated from the exports below when the scene starts: the
## road deck, the lane markings, the median barrier and lighting, the exit
## signs, the exit taper and ramp, guardrails with a gap at every exit, and a
## cluster of buildings. The car's collision is untouched - this node only adds
## visuals and static colliders for the guardrails, the barrier, the sign posts
## and the buildings on top of the scene's flat ground.

@export_group("Road")
## Length of the highway along Z, in metres. It spans the walled area.
@export var road_length: float = 4000.0
## Height of the road surface. The scene's ground collision top is at 2.0.
@export var surface_height: float = 2.01
@export var road_thickness: float = 0.1
## Width of the flat verge the highway lays down, and the strip buildings are
## clamped to. The generated desert continues outside it.
@export var world_width: float = 249.0
@export var lanes_per_direction: int = 3
@export var lane_width: float = 3.6
@export var median_width: float = 4.0
@export var shoulder_width: float = 2.5

@export_group("Markings")
@export var line_width: float = 0.2
@export var mark_thickness: float = 0.02
@export var dash_length: float = 4.0
@export var dash_gap: float = 8.0
## How far the markings sit above the road, to avoid z-fighting.
@export var marking_lift: float = 0.012

@export_group("Guardrail")
@export var rail_height: float = 0.8
@export var rail_thickness: float = 0.18
@export var post_spacing: float = 8.0
@export var post_size: float = 0.12

@export_group("Exits")
## Distance from each end of the highway to the first and last exit.
@export var exit_edge_margin: float = 500.0
## Distance between exits along Z. Sides alternate.
@export var exit_spacing: float = 600.0
## Length of the deceleration lane that opens the exit out of the shoulder.
@export var exit_taper_length: float = 70.0
## The guardrail stops this far before the taper and resumes this far after the
## exit point, where the ramp has already cleared the rail line.
@export var rail_clearance: float = 6.0
@export var ramp_length: float = 230.0
## Width of the ramp where it leaves the deceleration lane, in metres.
@export var ramp_width: float = 7.5
## Angle the ramp leaves the highway at, in degrees.
@export var ramp_angle_degrees: float = 8.0
## Spacing of the ramp strip stations along Z, in metres.
@export var ramp_step: float = 10.0
## How far the ramp surface sits above the road surface, to avoid z-fighting.
@export var ramp_lift: float = 0.004
@export var avenue_width: float = 12.0
@export var avenue_length: float = 200.0
## How far the painted edge of a ramp sits inside its asphalt, in metres.
@export var edge_line_inset: float = 0.5

@export_group("Buildings")
@export var buildings_per_row: int = 5
@export var building_rows: int = 2
@export var row_spacing: float = 30.0
## Half the length of the district along Z, in metres.
@export var district_row_spread: float = 70.0
## Gap between the avenue edge and the first row, in metres.
@export var building_setback: float = 8.0
@export var urban_size_min: Vector2 = Vector2(10.0, 10.0)
@export var urban_size_max: Vector2 = Vector2(20.0, 20.0)
@export var urban_height_min: float = 8.0
@export var urban_height_max: float = 34.0
@export var suburban_size_min: Vector2 = Vector2(8.0, 9.0)
@export var suburban_size_max: Vector2 = Vector2(13.0, 14.0)
@export var suburban_height_min: float = 3.2
@export var suburban_height_max: float = 5.4
@export var roof_height: float = 2.0
## Buildings are kept this far inside `world_width`.
@export var world_margin: float = 6.0

@export_group("Median Barrier")
@export var barrier_height: float = 0.9
@export var barrier_base_width: float = 0.6
@export var barrier_cap_width: float = 0.32
## Height of the wide part of the barrier, below the narrower cap.
@export var barrier_base_height: float = 0.35

@export_group("Lighting")
@export var light_spacing: float = 70.0
@export var light_height: float = 9.0
@export var light_arm_reach: float = 4.4
@export var light_pole_radius_top: float = 0.1
@export var light_pole_radius_bottom: float = 0.16
@export var light_arm_thickness: float = 0.12
@export var lamp_head_size: Vector3 = Vector3(1.1, 0.18, 0.5)
## How far the lamp head hangs below the cross arm, in metres.
@export var lamp_head_drop: float = 0.14

@export_group("Exit Signs")
## How far before the taper starts an exit sign stands, in metres.
@export var sign_lead_distance: float = 60.0
@export var sign_height: float = 6.4
@export var sign_panel_size: Vector2 = Vector2(6.0, 2.0)
@export var sign_panel_thickness: float = 0.12
## How far below the beam the top of the sign panel hangs, in metres.
@export var sign_panel_drop: float = 0.45
@export var sign_post_size: float = 0.25
@export var sign_beam_thickness: float = 0.35
@export var sign_label_font_size: int = 48
@export var sign_label_pixel_size: float = 0.012
@export var sign_district_font_size: int = 32

@export_group("Look")
@export var terrain_color: Color = Color(0.74, 0.65, 0.5)
@export var asphalt_color: Color = Color(0.16, 0.16, 0.17)
@export var marking_color: Color = Color(0.92, 0.92, 0.9)
@export var median_color: Color = Color(0.85, 0.68, 0.15)
@export var rail_color: Color = Color(0.62, 0.64, 0.66)
@export var barrier_color: Color = Color(0.62, 0.6, 0.57)
@export var pole_color: Color = Color(0.4, 0.42, 0.44)
@export var lamp_color: Color = Color(1.0, 0.9, 0.7)
@export var lamp_emission_energy: float = 2.0
@export var sign_color: Color = Color(0.05, 0.35, 0.16)
@export var sign_text_color: Color = Color(0.95, 0.96, 0.94)
@export var urban_colors: Array[Color] = [
	Color(0.55, 0.58, 0.63),
	Color(0.64, 0.62, 0.58),
	Color(0.46, 0.5, 0.56),
	Color(0.58, 0.56, 0.52),
]
@export var suburban_colors: Array[Color] = [
	Color(0.84, 0.8, 0.7),
	Color(0.78, 0.74, 0.66),
	Color(0.88, 0.84, 0.76),
]
@export var roof_colors: Array[Color] = [
	Color(0.45, 0.2, 0.16),
	Color(0.3, 0.31, 0.33),
	Color(0.5, 0.3, 0.2),
]
@export var world_seed: int = 7

var _rng: RandomNumberGenerator
var _half_width: float = 0.0
var _road_half_length: float = 0.0

var _terrain_material: StandardMaterial3D
var _asphalt_material: StandardMaterial3D
var _strip_asphalt_material: StandardMaterial3D
var _marking_material: StandardMaterial3D
var _strip_marking_material: StandardMaterial3D
var _median_material: StandardMaterial3D
var _rail_material: StandardMaterial3D
var _barrier_material: StandardMaterial3D
var _pole_material: StandardMaterial3D
var _lamp_material: StandardMaterial3D
var _sign_material: StandardMaterial3D
var _building_material: StandardMaterial3D
var _roof_material: StandardMaterial3D

var _dash_transforms: Array[Transform3D] = []
var _post_transforms: Array[Transform3D] = []
var _pole_transforms: Array[Transform3D] = []
var _arm_transforms: Array[Transform3D] = []
var _lamp_transforms: Array[Transform3D] = []
var _urban_transforms: Array[Transform3D] = []
var _urban_instance_colors: Array[Color] = []
var _suburban_transforms: Array[Transform3D] = []
var _suburban_instance_colors: Array[Color] = []
var _roof_transforms: Array[Transform3D] = []
var _roof_instance_colors: Array[Color] = []


func _ready() -> void:
	_rng = RandomNumberGenerator.new()
	_rng.seed = world_seed
	_half_width = (median_width + 2.0 * (lanes_per_direction * lane_width + shoulder_width)) * 0.5
	_road_half_length = road_length * 0.5

	_terrain_material = _make_material(terrain_color)
	_asphalt_material = _make_material(asphalt_color)
	_strip_asphalt_material = _make_material(asphalt_color, true)
	_marking_material = _make_material(marking_color)
	_strip_marking_material = _make_material(marking_color, true)
	_median_material = _make_material(median_color)
	_rail_material = _make_material(rail_color)
	_barrier_material = _make_material(barrier_color)
	_pole_material = _make_material(pole_color)
	_lamp_material = _make_emissive_material(lamp_color)
	_sign_material = _make_material(sign_color)
	_building_material = _make_instance_color_material()
	_roof_material = _make_instance_color_material()

	_build_terrain()
	_build_deck()

	var exits: Array[Dictionary] = _collect_exits()
	_build_markings(exits)
	_build_exits(exits)
	_build_guardrails(exits)
	_build_median_barrier()
	_build_lighting()
	_build_exit_signs(exits)
	_build_instances()


func _build_terrain() -> void:
	_add_box(
		Vector3(world_width, road_thickness, road_length),
		Vector3(0.0, surface_height - road_thickness * 0.5 - 0.01, 0.0),
		_terrain_material
	)


func _build_deck() -> void:
	var size := Vector3(_half_width * 2.0, road_thickness, road_length)
	var deck := _add_box(
		size, Vector3(0.0, surface_height - road_thickness * 0.5, 0.0), _asphalt_material
	)
	var shape := BoxShape3D.new()
	shape.size = size
	TireSurface.add_proxy(deck, shape, TireSurface.Kind.ASPHALT)


func _build_markings(exits: Array[Dictionary]) -> void:
	var top: float = surface_height + marking_lift
	var center_y: float = top - mark_thickness * 0.5
	var lane_edge: float = _half_width - shoulder_width
	var median_edge: float = median_width * 0.5

	for side: int in [-1, 1]:
		# Solid line along the median.
		_add_box(
			Vector3(line_width, mark_thickness, road_length),
			Vector3(side * median_edge, center_y, 0.0),
			_median_material
		)
		# Dashed line between each pair of lanes.
		for lane_index: int in range(1, lanes_per_direction):
			_add_dash_line(side * (median_edge + float(lane_index) * lane_width), center_y)
		# Solid line at the outer lane edge, broken at every exit.
		_build_edge_line(side, lane_edge, center_y, exits)


## Draws the outer edge line in the stretches between exits, so the
## deceleration lane of an exit is not painted shut.
func _build_edge_line(
	side: int,
	x: float,
	y: float,
	exits: Array[Dictionary]
) -> void:
	var gaps: Array[Vector2] = []
	for exit: Dictionary in exits:
		if exit["side"] == side:
			var exit_z: float = exit["z"]
			gaps.append(Vector2(
				exit_z - exit_taper_length - rail_clearance,
				exit_z + rail_clearance
			))
	gaps.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)

	var start: float = -_road_half_length
	for gap: Vector2 in gaps:
		_add_line_segment(x, y, start, gap.x)
		start = gap.y
	_add_line_segment(x, y, start, _road_half_length)


func _add_line_segment(x: float, y: float, z_start: float, z_end: float) -> void:
	var length: float = z_end - z_start
	if length <= dash_length:
		return

	_add_box(
		Vector3(line_width, mark_thickness, length),
		Vector3(x, y, (z_start + z_end) * 0.5),
		_marking_material
	)


func _add_dash_line(x: float, y: float) -> void:
	var period: float = dash_length + dash_gap
	var z: float = -_road_half_length + dash_length * 0.5

	while z < _road_half_length:
		_dash_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, y, z)))
		z += period


## Exits alternate sides and alternate between an urban and a suburban district.
func _collect_exits() -> Array[Dictionary]:
	var exits: Array[Dictionary] = []
	var z: float = -_road_half_length + exit_edge_margin
	var index: int = 0

	while z <= _road_half_length - exit_edge_margin:
		exits.append({
			"z": z,
			"side": -1 if index % 2 == 0 else 1,
			"urban": index % 2 == 0,
			"index": index,
		})
		index += 1
		z += exit_spacing

	return exits


func _build_exits(exits: Array[Dictionary]) -> void:
	for exit: Dictionary in exits:
		_build_exit(exit)


func _build_exit(exit: Dictionary) -> void:
	var side: int = exit["side"]
	var exit_z: float = exit["z"]
	var taper: Array[Dictionary] = _taper_stations(side, exit_z)
	var ramp: Array[Dictionary] = _ramp_stations(side, exit_z)

	# One asphalt surface: taper, ramp and avenue, without a seam between them.
	var stations: Array[Dictionary] = []
	for index: int in range(taper.size() - 1):
		stations.append(taper[index])
	stations.append_array(ramp)
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	for station: Dictionary in stations:
		var x: float = station["x"]
		var width: float = station["width"]
		inner.append(Vector2(x, station["z"]))
		outer.append(Vector2(x + float(side) * width, station["z"]))
	_add_plan_strip(inner, outer, _strip_asphalt_material, surface_height + ramp_lift)

	_build_ramp_markings(side, exit_z, taper, ramp)
	_build_district(_avenue_center(side, exit_z), side, exit["urban"])


## Taper stations run from the point where the deceleration lane opens to the
## ramp mouth. The last station is the ramp mouth itself.
func _taper_stations(side: int, exit_z: float) -> Array[Dictionary]:
	var stations: Array[Dictionary] = []
	var steps: int = maxi(1, int(ceil(exit_taper_length / ramp_step)))

	for index: int in range(steps + 1):
		var t: float = float(index) / float(steps)
		stations.append({
			"z": exit_z - exit_taper_length * (1.0 - t),
			"x": float(side) * _half_width,
			"width": lerpf(0.0, ramp_width, t),
		})

	return stations


## Ramp and avenue stations: the ramp leaves at `ramp_angle_degrees` and widens
## to the avenue width, then the avenue runs parallel to the highway.
func _ramp_stations(side: int, exit_z: float) -> Array[Dictionary]:
	var stations: Array[Dictionary] = []
	var tan_angle: float = tan(deg_to_rad(ramp_angle_degrees))
	var total: float = ramp_length + avenue_length
	var steps: int = maxi(2, int(ceil(total / ramp_step)))

	for index: int in range(steps + 1):
		var distance: float = total * float(index) / float(steps)
		var offset: float = minf(distance, ramp_length) * tan_angle
		var width: float = lerpf(
			ramp_width,
			avenue_width,
			clampf(distance / ramp_length, 0.0, 1.0)
		)
		stations.append({
			"z": exit_z + distance,
			"x": float(side) * (_half_width + offset),
			"width": width,
		})

	return stations


func _build_ramp_markings(
	side: int,
	exit_z: float,
	taper: Array[Dictionary],
	ramp: Array[Dictionary]
) -> void:
	var y: float = surface_height + ramp_lift + marking_lift
	var half_line: float = line_width * 0.5
	var side_f: float = float(side)

	# The outer edge of the deceleration lane, painted so the exit reads open.
	var gore_inner := PackedVector2Array()
	var gore_outer := PackedVector2Array()
	for station: Dictionary in taper:
		var edge: float = station["x"] + side_f * station["width"]
		var z: float = station["z"]
		gore_inner.append(Vector2(edge - side_f * half_line, z))
		gore_outer.append(Vector2(edge + side_f * half_line, z))
	_add_plan_strip(gore_inner, gore_outer, _strip_marking_material, y)

	# Both edges of the ramp and the avenue.
	var inner_a := PackedVector2Array()
	var inner_b := PackedVector2Array()
	var outer_a := PackedVector2Array()
	var outer_b := PackedVector2Array()
	for station: Dictionary in ramp:
		var x: float = station["x"]
		var width: float = station["width"]
		var inset: float = minf(edge_line_inset, width * 0.25)
		var z: float = station["z"]
		var inner_x: float = x + side_f * inset
		var outer_x: float = x + side_f * (width - inset)
		inner_a.append(Vector2(inner_x - side_f * half_line, z))
		inner_b.append(Vector2(inner_x + side_f * half_line, z))
		outer_a.append(Vector2(outer_x - side_f * half_line, z))
		outer_b.append(Vector2(outer_x + side_f * half_line, z))
	_add_plan_strip(inner_a, inner_b, _strip_marking_material, y)
	_add_plan_strip(outer_a, outer_b, _strip_marking_material, y)


func _avenue_center(side: int, exit_z: float) -> Vector3:
	var offset: float = ramp_length * tan(deg_to_rad(ramp_angle_degrees))
	var x: float = float(side) * (_half_width + offset + avenue_width * 0.5)
	var z: float = exit_z + ramp_length + avenue_length * 0.5

	return Vector3(x, surface_height, z)


func _build_district(center: Vector3, side: int, urban: bool) -> void:
	var size_min: Vector2 = urban_size_min if urban else suburban_size_min
	var size_max: Vector2 = urban_size_max if urban else suburban_size_max
	var height_min: float = urban_height_min if urban else suburban_height_min
	var height_max: float = urban_height_max if urban else suburban_height_max
	var palette: Array[Color] = urban_colors if urban else suburban_colors
	var outward: float = avenue_width * 0.5 + building_setback

	for row_index: int in building_rows:
		for slot: int in buildings_per_row:
			var size_xz := Vector2(
				_rng.randf_range(size_min.x, size_max.x),
				_rng.randf_range(size_min.y, size_max.y)
			)
			var x: float = center.x + float(side) * (
				outward + float(row_index) * row_spacing + size_xz.x * 0.5
			)
			var z: float = center.z - district_row_spread + (
				float(slot) + 0.5
			) * (district_row_spread * 2.0 / float(buildings_per_row))

			if absf(x) + size_xz.x * 0.5 > world_width * 0.5 - world_margin:
				continue

			var height: float = _rng.randf_range(height_min, height_max)
			var position := Vector3(x, surface_height + height * 0.5, z)
			var size := Vector3(size_xz.x, height, size_xz.y)
			var color: Color = palette[_rng.randi_range(0, palette.size() - 1)]

			if urban:
				_urban_transforms.append(_instance_transform(size, position))
				_urban_instance_colors.append(color)
			else:
				_suburban_transforms.append(_instance_transform(size, position))
				_suburban_instance_colors.append(color)
				_add_roof(size, position)

			_add_collider(size, position)


func _add_roof(size: Vector3, position: Vector3) -> void:
	var height: float = roof_height * _rng.randf_range(0.85, 1.15)
	var roof_size := Vector3(size.x * 1.06, height, size.z * 1.06)
	var roof_position := Vector3(
		position.x,
		surface_height + size.y + height * 0.5,
		position.z
	)
	var color: Color = roof_colors[_rng.randi_range(0, roof_colors.size() - 1)]

	_roof_transforms.append(_instance_transform(roof_size, roof_position))
	_roof_instance_colors.append(color)


func _build_guardrails(exits: Array[Dictionary]) -> void:
	for side: int in [-1, 1]:
		var gaps: Array[Vector2] = []
		for exit: Dictionary in exits:
			if exit["side"] == side:
				var exit_z: float = exit["z"]
				gaps.append(Vector2(
					exit_z - exit_taper_length - rail_clearance,
					exit_z + rail_clearance
				))
		gaps.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)

		var segment_start: float = -_road_half_length
		for gap: Vector2 in gaps:
			_add_rail_segment(side, segment_start, gap.x)
			segment_start = gap.y
		_add_rail_segment(side, segment_start, _road_half_length)


func _add_rail_segment(side: int, z_start: float, z_end: float) -> void:
	var length: float = z_end - z_start
	if length <= post_spacing:
		return

	var x: float = float(side) * (_half_width + rail_thickness * 0.5)
	var y: float = surface_height + rail_height * 0.5
	var center_z: float = (z_start + z_end) * 0.5
	var size := Vector3(rail_thickness, rail_height, length)

	_add_box(size, Vector3(x, y, center_z), _rail_material)
	_add_collider(size, Vector3(x, y, center_z))

	var z: float = z_start + post_spacing * 0.5
	while z < z_end:
		_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, y, z)))
		z += post_spacing


func _build_median_barrier() -> void:
	var base_height: float = minf(barrier_base_height, barrier_height)
	var cap_height: float = barrier_height - base_height

	_add_box(
		Vector3(barrier_base_width, base_height, road_length),
		Vector3(0.0, surface_height + base_height * 0.5, 0.0),
		_barrier_material
	)
	if cap_height > 0.0:
		_add_box(
			Vector3(barrier_cap_width, cap_height, road_length),
			Vector3(0.0, surface_height + base_height + cap_height * 0.5, 0.0),
			_barrier_material
		)

	_add_collider(
		Vector3(barrier_base_width, barrier_height, road_length),
		Vector3(0.0, surface_height + barrier_height * 0.5, 0.0)
	)


## Lamp posts down the median, one arm over each carriageway. The heads are
## emissive only - no light nodes, so the cost stays a handful of MultiMeshes.
func _build_lighting() -> void:
	var z: float = -_road_half_length + light_spacing * 0.5
	var arm_y: float = surface_height + light_height - light_pole_radius_top * 2.0
	var lamp_y: float = arm_y - lamp_head_drop

	while z < _road_half_length:
		_pole_transforms.append(Transform3D(
			Basis.IDENTITY,
			Vector3(0.0, surface_height + light_height * 0.5, z)
		))
		_arm_transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.0, arm_y, z)))
		for side: float in [-1.0, 1.0]:
			_lamp_transforms.append(Transform3D(
				Basis.IDENTITY,
				Vector3(side * light_arm_reach, lamp_y, z)
			))
		z += light_spacing


## A gantry over the carriageway that uses the exit, `sign_lead_distance` plus
## the taper before the exit opens. The `side = 1` exits belong to the +Z
## carriageway, so their panels face -Z.
func _build_exit_signs(exits: Array[Dictionary]) -> void:
	for exit: Dictionary in exits:
		_build_exit_sign(exit)


func _build_exit_sign(exit: Dictionary) -> void:
	var side: int = exit["side"]
	var side_f: float = float(side)
	var sign_z: float = exit["z"] - exit_taper_length - sign_lead_distance
	var inner_x: float = side_f * (median_width * 0.5 + sign_post_size)
	var outer_x: float = side_f * (_half_width - sign_post_size)
	var panel_x: float = side_f * (median_width * 0.5 + _half_width) * 0.5
	var facing: float = -1.0 if side > 0 else 1.0
	var yaw: float = 0.0 if facing > 0.0 else PI

	for post_x: float in [inner_x, outer_x]:
		_add_box(
			Vector3(sign_post_size, sign_height, sign_post_size),
			Vector3(post_x, surface_height + sign_height * 0.5, sign_z),
			_pole_material
		)
		_add_collider(
			Vector3(sign_post_size, sign_height, sign_post_size),
			Vector3(post_x, surface_height + sign_height * 0.5, sign_z)
		)

	_add_box(
		Vector3(absf(outer_x - inner_x), sign_beam_thickness, sign_beam_thickness),
		Vector3((inner_x + outer_x) * 0.5, surface_height + sign_height, sign_z),
		_pole_material
	)

	var panel_y: float = surface_height + sign_height - sign_panel_drop - sign_panel_size.y * 0.5
	_add_box(
		Vector3(sign_panel_size.x, sign_panel_size.y, sign_panel_thickness),
		Vector3(panel_x, panel_y, sign_z),
		_sign_material,
		yaw
	)

	var label_z: float = sign_z + facing * (sign_panel_thickness * 0.5 + 0.01)
	_add_sign_label(
		"EXIT %d" % (int(exit["index"]) + 1),
		Vector3(panel_x, panel_y + sign_panel_size.y * 0.22, label_z),
		yaw,
		sign_label_font_size,
		sign_label_pixel_size
	)
	_add_sign_label(
		"URBAN" if exit["urban"] else "SUBURBAN",
		Vector3(panel_x, panel_y - sign_panel_size.y * 0.22, label_z),
		yaw,
		sign_district_font_size,
		sign_label_pixel_size
	)


func _add_sign_label(
	text: String,
	center: Vector3,
	yaw: float,
	font_size: int,
	pixel_size: float
) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.modulate = sign_text_color
	label.shaded = false
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = center
	label.rotation = Vector3(0.0, yaw, 0.0)
	add_child(label)


func _build_instances() -> void:
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(line_width, mark_thickness, dash_length)
	_add_multimesh(dash_mesh, _marking_material, _dash_transforms)

	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(post_size, rail_height, post_size)
	_add_multimesh(post_mesh, _rail_material, _post_transforms)

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = light_pole_radius_top
	pole_mesh.bottom_radius = light_pole_radius_bottom
	pole_mesh.height = light_height
	pole_mesh.radial_segments = 8
	_add_multimesh(pole_mesh, _pole_material, _pole_transforms)

	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(
		light_arm_reach * 2.0,
		light_arm_thickness,
		light_arm_thickness
	)
	_add_multimesh(arm_mesh, _pole_material, _arm_transforms)

	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = lamp_head_size
	_add_multimesh(lamp_mesh, _lamp_material, _lamp_transforms)

	var building_mesh := BoxMesh.new()
	building_mesh.size = Vector3.ONE
	_add_multimesh(building_mesh, _building_material, _urban_transforms, _urban_instance_colors)
	_add_multimesh(
		building_mesh, _building_material, _suburban_transforms, _suburban_instance_colors
	)

	var roof_mesh := PrismMesh.new()
	roof_mesh.size = Vector3.ONE
	_add_multimesh(roof_mesh, _roof_material, _roof_transforms, _roof_instance_colors)


func _add_multimesh(
	mesh: Mesh,
	material: Material,
	transforms: Array[Transform3D],
	colors: Array[Color] = []
) -> void:
	if transforms.is_empty():
		return

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = not colors.is_empty()
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()

	for index: int in transforms.size():
		multimesh.set_instance_transform(index, transforms[index])
		if multimesh.use_colors:
			multimesh.set_instance_color(index, colors[index])

	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = material
	add_child(instance)


func _add_box(
	size: Vector3,
	center: Vector3,
	material: Material,
	yaw: float = 0.0
) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size

	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.transform = Transform3D(Basis(Vector3.UP, yaw), center)
	add_child(instance)

	return instance


## Builds a flat surface from two matching rows of plan points. The strip is
## single-sided, so its material must not cull back faces.
func _add_plan_strip(
	inner: PackedVector2Array,
	outer: PackedVector2Array,
	material: Material,
	y: float
) -> void:
	if inner.size() < 2 or inner.size() != outer.size():
		return

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in range(inner.size() - 1):
		var a := Vector3(inner[index].x, y, inner[index].y)
		var b := Vector3(outer[index].x, y, outer[index].y)
		var c := Vector3(inner[index + 1].x, y, inner[index + 1].y)
		var d := Vector3(outer[index + 1].x, y, outer[index + 1].y)
		_add_strip_vertex(surface, a)
		_add_strip_vertex(surface, b)
		_add_strip_vertex(surface, c)
		_add_strip_vertex(surface, b)
		_add_strip_vertex(surface, d)
		_add_strip_vertex(surface, c)

	var instance := MeshInstance3D.new()
	instance.mesh = surface.commit()
	instance.material_override = material
	add_child(instance)

	if material == _strip_asphalt_material:
		TireSurface.add_proxy(instance, instance.mesh.create_trimesh_shape(), TireSurface.Kind.ASPHALT)


func _add_strip_vertex(surface: SurfaceTool, vertex: Vector3) -> void:
	surface.set_normal(Vector3.UP)
	surface.add_vertex(vertex)


func _add_collider(size: Vector3, center: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = center

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box

	body.add_child(shape)
	add_child(body)


func _instance_transform(size: Vector3, center: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY.scaled(size), center)


func _make_material(color: Color, cull_disabled: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	if cull_disabled:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED

	return material


func _make_emissive_material(color: Color) -> StandardMaterial3D:
	var material := _make_material(color)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = lamp_emission_energy

	return material


func _make_instance_color_material() -> StandardMaterial3D:
	var material := _make_material(Color.WHITE)
	material.vertex_color_use_as_albedo = true

	return material
