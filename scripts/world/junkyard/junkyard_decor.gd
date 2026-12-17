class_name JunkyardDecor
extends Node3D
## Dressing for one junkyard: corrugated sheets on the walls, a gate arch with
## the yard's name, wreck piles, tyre stacks, barrels, a crane, a crusher, the
## office shack around the counter, a dirt floor, oil stains, loose junk and
## lamps that switch on at night.
##
## Everything comes from the yard's variation seed, so each yard looks different
## but the same on every run and every peer. Nothing with collision goes into
## the clear zones (red zone, the drive from the gate to it and the bays).
## Positions are in yard space (the Junkyard node), floor top at y = 0.15.

const INNER_X := 31.66
const OUTER_X := 32.82
const INNER_Z := 44.0
const OUTER_Z := 45.15
const WALL_TOP := 7.3
const GATE_HALF := 9.06
const FLOOR_Y := 0.15
## Mixed into the yard seed so the three yards get different palettes and crane corners.
const SEED_SALT := 4

## The office shack (x/z) around the counter, its door (x range, south wall)
## and window (z range, east wall).
const SHACK := Rect2(-6.3, -7.6, 7.8, 8.2)
const SHACK_DOOR := Vector2(-3.0, -1.4)
const SHACK_WINDOW := Vector2(-6.0, -3.0)
const SHACK_LOW := 3.0
const SHACK_HIGH := 3.5
const CREAM_PAPER := Color(0.95, 0.92, 0.85, 0.0)

## Free of anything with collision: red zone with the way to it, the drive from
## the gate and both bay rows up to the walls, and the gate opening.
const CLEAR_ZONES: Array[Rect2] = [
	Rect2(-11.4, -32.3, 13.4, 23.6),
	Rect2(2.0, -32.3, 29.6, 64.6),
	Rect2(14.0, -44.0, 17.6, 88.0),
	Rect2(31.6, -8.95, 1.3, 17.9),
]

## Where junk may go.
const NORTH_STRIP := Rect2(-6.0, 32.6, 20.0, 10.9)
const SOUTH_STRIP := Rect2(-6.0, -43.5, 20.0, 9.1)
const NORTH_CORNER := Rect2(-31.2, 34.4, 24.6, 9.1)
const SOUTH_CORNER := Rect2(-31.2, -43.5, 24.6, 9.1)
const FRONT_STRIP := Rect2(-6.2, 1.4, 2.2, 29.6)

const PALETTES: Array = [
	# Rusty.
	[Color(0.95, 0.52, 0.3, 0.9), Color(0.85, 0.45, 0.27, 0.95), Color(0.82, 0.8, 0.75, 0.5),
		Color(1.0, 0.52, 0.4, 0.7), Color(0.8, 0.42, 0.25, 1.0)],
	# Galvanised.
	[Color(0.8, 0.79, 0.75, 0.3), Color(0.74, 0.73, 0.69, 0.4), Color(0.66, 0.65, 0.62, 0.55),
		Color(0.95, 0.52, 0.3, 0.9), Color(0.92, 0.8, 0.6, 0.5)],
	# Painted odds and ends.
	[Color(0.6, 0.68, 0.85, 0.55), Color(0.92, 0.8, 0.6, 0.5), Color(0.95, 0.52, 0.3, 0.9),
		Color(1.0, 0.5, 0.4, 0.6), Color(0.82, 0.8, 0.75, 0.4)],
]
const MACHINE_PAINT: Array[Color] = [
	Color(1.0, 0.74, 0.28, 0.6), Color(0.95, 0.5, 0.26, 0.75), Color(1.0, 0.88, 0.66, 0.6),
	Color(0.62, 0.7, 0.86, 0.6),
]
const BARREL_COLORS: Array[Color] = [
	Color(0.6, 0.3, 0.18, 0.9), Color(0.36, 0.45, 0.6, 0.6), Color(0.85, 0.65, 0.22, 0.6),
	Color(0.62, 0.2, 0.16, 0.6), Color(0.2, 0.19, 0.18, 0.4),
]

## 0 = from the junkyard's site name.
@export var variation_seed: int = 0
## Lamps light up while the sun is lower than this.
@export_range(-30.0, 30.0, 0.5, "suffix:°") var lamp_on_below_degrees: float = 6.0
@export_group("Visibility")
@export_range(50.0, 2000.0, 10.0, "suffix:m") var wreck_range: float = 900.0
@export_range(50.0, 2000.0, 10.0, "suffix:m") var prop_range: float = 320.0
@export_range(20.0, 1000.0, 5.0, "suffix:m") var detail_range: float = 130.0

## Yard x/z bounds of everything with collision.
var footprints: Array[Rect2] = []
## Wreck, tyre, barrel, junk and oil instances, by multimesh name.
var instance_counts: Dictionary = {}
var lamps: Array[Light3D] = []
var resolved_seed: int = 0
var crane_corner: StringName = &""

var _rng := RandomNumberGenerator.new()
var _body: StaticBody3D
var _instances: Dictionary = {}
var _wreck_keys: Array[Vector3i] = []
var _wreck_size := Vector3(2.0, 1.6, 4.6)
var _palette: Array = []
var _lens: StandardMaterial3D
var _lit: bool = false
var _sun_source: Node
var _sheet_material: ShaderMaterial


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var yard := get_parent() as Junkyard
	resolved_seed = variation_seed
	if resolved_seed == 0:
		resolved_seed = yard.get_variation_seed() if yard != null else 1
	build(yard)
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(update_lamps)
	add_child(timer)
	update_lamps.call_deferred()


func build(yard: Junkyard) -> void:
	_rng.seed = resolved_seed + SEED_SALT
	_sheet_material = ShaderMaterial.new()
	_sheet_material.shader = preload("res://scripts/world/junkyard/sheet_metal.gdshader")
	_palette = PALETTES[_rng.randi() % PALETTES.size()]
	var north := _rng.randf() < 0.5
	crane_corner = &"north" if north else &"south"
	_body = StaticBody3D.new()
	_body.name = "DecorCollision"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_lens = StandardMaterial3D.new()
	_lens.albedo_color = Color(1.0, 0.93, 0.78)
	_lens.emission_enabled = true
	_lens.emission = Color(1.0, 0.85, 0.6)
	_lens.emission_energy_multiplier = 0.0
	_pick_wrecks()
	_dress_floor(yard)

	var sheets := IslandMeshes.begin()
	var props := IslandMeshes.begin()
	_clad_walls(sheets)
	_build_gate(props, yard)
	_build_crane(NORTH_CORNER if north else SOUTH_CORNER, north)
	_build_crusher(props, SOUTH_CORNER if north else NORTH_CORNER, not north)
	_wreck_rows(NORTH_STRIP, true)
	_wreck_rows(SOUTH_STRIP, false)
	_build_shack(sheets, props)
	_build_lamps(props)
	_scatter_tires()
	_scatter_barrels()
	_scatter_junk()
	_scatter_oil()
	_add_mesh("Sheets", sheets.commit(), 0.0)
	_add_mesh("Props", props.commit(), 0.0)
	_flush_instances()


## True when nothing with collision lies in a clear zone or outside the walls.
func layout_problems() -> Array[String]:
	var problems: Array[String] = []
	var walls := Rect2(-OUTER_X, -OUTER_Z, OUTER_X * 2.0, OUTER_Z * 2.0)
	for rect: Rect2 in footprints:
		if not walls.encloses(rect):
			problems.append("outside walls %s" % rect)
		for zone: Rect2 in CLEAR_ZONES:
			if rect.intersects(zone):
				problems.append("%s in clear zone %s" % [rect, zone])
	return problems


func is_lit() -> bool:
	return _lit


## Switches the lamps for the current sun height.
func update_lamps() -> void:
	set_lamps_lit(_is_night())


func set_lamps_lit(on: bool) -> void:
	_lit = on
	for lamp: Light3D in lamps:
		lamp.visible = on
	_lens.emission_energy_multiplier = 5.0 if on else 0.0


func _is_night() -> bool:
	if not is_instance_valid(_sun_source):
		_sun_source = null
		for node: Node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			if "sun_elevation_degrees" in node:
				_sun_source = node
				break
	if _sun_source == null:
		return false
	return float(_sun_source.get("sun_elevation_degrees")) < lamp_on_below_degrees


# --- floor and walls -------------------------------------------------------


func _dress_floor(yard: Junkyard) -> void:
	if yard == null:
		return
	var model: Node = yard.get_node_or_null(^"Model")
	var floor_mesh := model.find_child("Cube", true, false) as MeshInstance3D if model else null
	if floor_mesh == null or floor_mesh.mesh == null:
		return
	var original := floor_mesh.mesh.surface_get_material(0) as BaseMaterial3D
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/world/junkyard/junkyard_ground.gdshader")
	if original != null:
		material.set_shader_parameter(&"base_texture", original.albedo_texture)
	material.set_shader_parameter(&"seed", float(resolved_seed % 97))
	floor_mesh.set_surface_override_material(0, material)


func _clad_walls(st: SurfaceTool) -> void:
	var a := Vector3(-INNER_X, 0, -INNER_Z)
	var b := Vector3(-INNER_X, 0, INNER_Z)
	var c := Vector3(INNER_X, 0, INNER_Z)
	var d := Vector3(INNER_X, 0, -INNER_Z)
	# Inner faces, facing into the yard; the gate wall in two parts.
	_clad_run(st, a, b, Vector3.RIGHT, FLOOR_Y - 0.05)
	_clad_run(st, b, c, Vector3.BACK * -1.0, FLOOR_Y - 0.05)
	_clad_run(st, c, Vector3(INNER_X, 0, GATE_HALF), Vector3.LEFT, FLOOR_Y - 0.05)
	_clad_run(st, Vector3(INNER_X, 0, -GATE_HALF), d, Vector3.LEFT, FLOOR_Y - 0.05)
	_clad_run(st, d, a, Vector3.BACK, FLOOR_Y - 0.05)
	# Outer faces.
	var oa := Vector3(-OUTER_X, 0, -OUTER_Z)
	var ob := Vector3(-OUTER_X, 0, OUTER_Z)
	var oc := Vector3(OUTER_X, 0, OUTER_Z)
	var od := Vector3(OUTER_X, 0, -OUTER_Z)
	_clad_run(st, oa, ob, Vector3.LEFT, -0.6)
	_clad_run(st, ob, oc, Vector3.BACK, -0.6)
	_clad_run(st, oc, Vector3(OUTER_X, 0, GATE_HALF), Vector3.RIGHT, -0.6)
	_clad_run(st, Vector3(OUTER_X, 0, -GATE_HALF), od, Vector3.RIGHT, -0.6)
	_clad_run(st, od, oa, Vector3.FORWARD, -0.6)


## Sheets along one wall face from `from` to `to`, standing out along `normal`.
func _clad_run(st: SurfaceTool, from: Vector3, to: Vector3, normal: Vector3, bottom: float) -> void:
	var length := from.distance_to(to)
	var u := (to - from) / length
	var at := 0.0
	var index := 0
	while at < length - 0.05:
		var width := minf(_rng.randf_range(0.85, 1.3), length - at)
		var height := WALL_TOP - bottom + _rng.randf_range(-0.7, 0.4)
		var color: Color = _sheet_color()
		var offset := 0.025 + 0.03 * float(index % 2)
		var origin := from + u * at + normal * offset + Vector3.UP * bottom
		JunkyardMeshes.sheet(st, origin, u, Vector3.UP, normal, minf(width + 0.05, length - at), height,
			color, _rng.randf_range(-0.02, 0.06))
		at += width
		index += 1
	# Patches over the seams.
	for i in int(length / 8.0):
		if _rng.randf() > 0.6:
			continue
		var w := _rng.randf_range(0.9, 2.0)
		var h := _rng.randf_range(0.7, 1.8)
		var along := _rng.randf_range(0.0, maxf(0.0, length - w))
		var y := _rng.randf_range(0.5, WALL_TOP - h - 0.6)
		JunkyardMeshes.sheet(st, from + u * along + normal * 0.12 + Vector3.UP * (FLOOR_Y + y),
			u, Vector3.UP, normal, w, h, _sheet_color(), 0.0, 0.035)


func _sheet_color() -> Color:
	var color: Color = _palette[_rng.randi() % _palette.size()]
	var alpha := color.a
	color = color.darkened(_rng.randf_range(0.0, 0.14))
	color.a = clampf(alpha + _rng.randf_range(-0.1, 0.1), 0.0, 1.0)
	return color


# --- gate ------------------------------------------------------------------


func _build_gate(st: SurfaceTool, yard: Junkyard) -> void:
	var x := (INNER_X + OUTER_X) * 0.5
	var iron: Color = _sheet_color().darkened(0.25)
	for side: float in [-1.0, 1.0]:
		var post := Vector3(x, 5.6, side * 9.48)
		JunkyardMeshes.box(st, post, Vector3(1.14, 11.2, 0.96), iron)
		_collide_box(post, Vector3(1.14, 11.2, 0.96))
		# A tyre on top of each post and hubcaps on the road side.
		_add_instance("Tires", JunkyardMeshes.tire(), Transform3D(Basis(Vector3.UP, side), Vector3(x, 11.2, side * 9.48)), prop_range)
		for y: float in [3.0, 4.4]:
			IslandMeshes.add_prism(st, Vector3(OUTER_X + 0.08, y, side * 9.48), Vector3(OUTER_X + 0.16, y, side * 9.48),
				0.36, 0.3, 10, Color(0.75, 0.74, 0.7, 0.4), JunkyardMeshes.IRON)
	JunkyardMeshes.box(st, Vector3(x, 9.6, 0), Vector3(0.6, 2.6, 21.2), iron)
	JunkyardMeshes.box(st, Vector3(x + 0.33, 9.6, 0), Vector3(0.06, 2.2, 18.6), JunkyardMeshes.CREAM)
	JunkyardMeshes.box(st, Vector3(x - 0.33, 9.6, 0), Vector3(0.06, 2.2, 18.6), JunkyardMeshes.CREAM)
	# Name plate hanging under the beam.
	for z: float in [-3.6, 3.6]:
		JunkyardMeshes.rod(st, Vector3(x, 8.3, z), Vector3(x, 7.9, z), 0.04, JunkyardMeshes.DARK, 4)
	JunkyardMeshes.box(st, Vector3(x, 7.5, 0), Vector3(0.14, 0.85, 8.6), _palette[0])
	var title := (yard.display_name if yard != null else "Junkyard").to_upper()
	_label("GateTitle", "JUNKYARD", Vector3(x + 0.38, 9.6, 0), PI * 0.5, 132, 0.02)
	_label("GateTitleBack", "JUNKYARD", Vector3(x - 0.38, 9.6, 0), -PI * 0.5, 132, 0.02)
	_label("GateName", title, Vector3(x + 0.09, 7.5, 0), PI * 0.5, 64, 0.0125)
	_label("GateNameBack", "DRIVE SAFE", Vector3(x - 0.09, 7.5, 0), -PI * 0.5, 64, 0.0125)


func _label(label_name: String, text: String, at: Vector3, yaw: float, size: int, pixel: float) -> Label3D:
	var label := Label3D.new()
	label.name = label_name
	label.text = text
	label.font_size = size
	label.pixel_size = pixel
	label.outline_size = maxi(6, size / 8)
	label.double_sided = false
	label.modulate = Color(0.42, 0.16, 0.07)
	label.outline_modulate = Color(0.98, 0.9, 0.72)
	label.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	add_child(label)
	return label


# --- big pieces ------------------------------------------------------------


func _build_crane(region: Rect2, north: bool) -> void:
	var z_mid := region.get_center().y
	var base := Vector3(region.position.x + 8.0, FLOOR_Y, z_mid + _rng.randf_range(-0.4, 0.4))
	# The pile the crane works on, in the east half of the corner.
	var pile_z := z_mid + (1.2 if north else -1.2)
	var stacks: Array[Vector3] = []
	for x: float in [region.end.x - 7.6, region.end.x - 2.6]:
		stacks.append(Vector3(x, FLOOR_Y, pile_z + (1.15 if north else -1.15)))
		stacks.append(Vector3(x, FLOOR_Y, pile_z - (1.15 if north else -1.15)))
	for i in stacks.size():
		_wreck_stack(stacks[i], [3, 2, 2, 1][i] if _rng.randf() < 0.5 else [2, 1, 3, 2][i], PI * 0.5)
	var target := Vector3(region.end.x - 5.1, FLOOR_Y, pile_z)
	var flat := Vector3(target.x - base.x, 0, target.z - base.z)
	var yaw := atan2(flat.x, flat.z)
	var reach := flat.length() - 0.3
	var tip_height := 17.0 + _rng.randf_range(0.0, 3.0)
	var hook := 9.0 + _rng.randf_range(0.0, 1.5)
	var basis := Basis(Vector3.UP, yaw)
	var crane := MeshInstance3D.new()
	crane.name = "Crane"
	crane.mesh = JunkyardMeshes.crane(MACHINE_PAINT[_rng.randi() % MACHINE_PAINT.size()], reach, tip_height, hook)
	crane.material_override = _sheet_material
	crane.transform = Transform3D(basis, base)
	add_child(crane)
	_collide_box(base + Vector3(0, 2.1, 0), Vector3(4.3, 4.2, 6.3), yaw)
	# A wreck hanging from the magnet.
	var key: Vector3i = _wreck_keys[_rng.randi() % _wreck_keys.size()]
	var mesh := SalvageMeshes.wreck(key.x, key.y, key.z)
	var bounds := mesh.get_aabb()
	var hang := Basis(Vector3.UP, yaw + 0.4) * Basis(Vector3.RIGHT, 0.12)
	var magnet := base + basis * Vector3(0.55, 0, reach)
	var origin := Vector3(magnet.x, FLOOR_Y + hook - bounds.end.y - 0.05, magnet.z)
	_add_instance(_wreck_name(key), mesh, Transform3D(hang, origin - hang * Vector3(bounds.get_center().x, 0, bounds.get_center().z)), wreck_range)


func _build_crusher(st: SurfaceTool, region: Rect2, north: bool) -> void:
	var wall_z := region.end.y - 2.1 if north else region.position.y + 2.1
	var center := Vector3(region.position.x + 15.6, FLOOR_Y, wall_z)
	var flip := 0.0 if north else PI
	var mesh := JunkyardMeshes.crusher(MACHINE_PAINT[_rng.randi() % MACHINE_PAINT.size()])
	var arrays: Array = mesh.surface_get_arrays(0)
	var basis := Basis(Vector3.UP, flip)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in vertices.size():
		st.set_normal(basis * normals[i])
		st.set_color(colors[i])
		st.add_vertex(center + basis * vertices[i])
	_collide_box(center + Vector3(0, 2.0, 0), Vector3(8.0, 4.0, 3.9))
	# A car half crushed inside, flattened ones stacked beside.
	_wreck_stack(center + basis * Vector3(-0.6, 1.0, 0), 1, PI * 0.5, true, false)
	for x: float in [region.position.x + 2.6, region.position.x + 7.6, region.end.x - 2.4]:
		_wreck_stack(Vector3(x, FLOOR_Y, wall_z + _rng.randf_range(-0.2, 0.2)), _rng.randi_range(3, 5), PI * 0.5, true)


func _wreck_rows(region: Rect2, wall_at_end: bool) -> void:
	var depth := _wreck_size.x + 0.35
	var rows := int((region.size.y - 1.2) / depth)
	for row in rows:
		var z := region.end.y - 0.3 - (row + 0.5) * depth if wall_at_end else region.position.y + 0.3 + (row + 0.5) * depth
		var x := region.position.x + 0.3 + _rng.randf_range(0.0, 1.0)
		while x + _wreck_size.z <= region.end.x - 0.3:
			var most: int = [3, 2, 1, 1][mini(row, 3)]
			var levels := _rng.randi_range(0 if row > 0 else 1, most)
			if levels > 0:
				_wreck_stack(Vector3(x + _wreck_size.z * 0.5, FLOOR_Y, z), levels, PI * 0.5)
			x += _wreck_size.z + _rng.randf_range(0.25, 1.0)


## Wrecks stacked at `center` (floor level), long axis turned by `yaw`.
func _wreck_stack(center: Vector3, levels: int, yaw: float, crushed: bool = false, solid: bool = true) -> void:
	var top := center.y
	var squash := Vector3(1.0, 0.36, 0.86) if crushed else Vector3.ONE
	for level in levels:
		var key: Vector3i = _wreck_keys[_rng.randi() % _wreck_keys.size()]
		var mesh := SalvageMeshes.wreck(key.x, key.y, key.z)
		var bounds := mesh.get_aabb()
		var turn := yaw + _rng.randf_range(-0.12, 0.12) + (PI if _rng.randf() < 0.5 else 0.0)
		var basis := Basis(Vector3.UP, turn)
		if level > 0:
			basis = Basis(Vector3.RIGHT, _rng.randf_range(-0.05, 0.05)) * basis
		basis = basis * Basis.from_scale(squash)
		var shift := Vector3(_rng.randf_range(-0.2, 0.2), 0, _rng.randf_range(-0.15, 0.15)) if level > 0 else Vector3.ZERO
		var origin := center + shift
		origin.y = top - bounds.position.y * squash.y
		origin -= basis * Vector3(bounds.get_center().x, 0, bounds.get_center().z)
		_add_instance(_wreck_name(key), mesh, Transform3D(basis, origin), wreck_range)
		top += bounds.size.y * squash.y * 0.9
	if solid and levels > 0:
		var size := Vector3(_wreck_size.x * squash.x, top - center.y, _wreck_size.z * squash.z)
		_collide_box(Vector3(center.x, (center.y + top) * 0.5, center.z), size, yaw)


# --- office shack ----------------------------------------------------------


func _build_shack(sheets: SurfaceTool, props: SurfaceTool) -> void:
	var x0 := SHACK.position.x
	var x1 := SHACK.end.x
	var z0 := SHACK.position.y
	var z1 := SHACK.end.y
	var color: Color = _sheet_color()
	var door := Vector4(SHACK_DOOR.x - x0, SHACK_DOOR.y - x0, 0.0, 2.3)
	var window := Vector4(SHACK_WINDOW.x - z0, SHACK_WINDOW.y - z0, 1.05, 2.0)
	# Walls: start, end, outward normal, openings (u from, u to, y from, y to).
	var walls: Array = [
		[Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3.FORWARD, [door]],
		[Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3.RIGHT, [window]],
		[Vector3(x1, 0, z1), Vector3(x0, 0, z1), Vector3.BACK, []],
		[Vector3(x0, 0, z1), Vector3(x0, 0, z0), Vector3.LEFT, []],
	]
	for wall: Array in walls:
		_shack_wall(sheets, props, wall[0], wall[1], wall[2], wall[3], color)
	# Roof falling to the back wall, with an overhang.
	var high := Vector3(x1 + 0.5, FLOOR_Y + SHACK_HIGH + 0.08, 0)
	var low := Vector3(x0 - 0.4, FLOOR_Y + SHACK_LOW + 0.0, 0)
	var slope := (low - high).normalized()
	var roof_normal := Vector3.BACK.cross(slope).normalized()
	if roof_normal.y < 0.0:
		roof_normal = -roof_normal
	var z := z0 - 0.4
	while z < z1 + 0.4:
		var w := minf(0.95, z1 + 0.4 - z)
		JunkyardMeshes.sheet(sheets, Vector3(high.x, high.y, z), Vector3.BACK, slope, roof_normal,
			w + 0.04, high.distance_to(low), _sheet_color(), 0.0, 0.04)
		z += w
	# Door and window frames, sign.
	var wood := JunkyardMeshes.WOOD
	for x: float in [SHACK_DOOR.x - 0.06, SHACK_DOOR.y + 0.06]:
		JunkyardMeshes.box(props, Vector3(x, FLOOR_Y + 1.2, z0), Vector3(0.12, 2.4, 0.22), wood)
	JunkyardMeshes.box(props, Vector3((SHACK_DOOR.x + SHACK_DOOR.y) * 0.5, FLOOR_Y + 2.36, z0), Vector3(1.8, 0.12, 0.22), wood)
	for zz: float in [SHACK_WINDOW.x - 0.05, SHACK_WINDOW.y + 0.05]:
		JunkyardMeshes.box(props, Vector3(x1, FLOOR_Y + 1.52, zz), Vector3(0.22, 1.05, 0.1), wood)
	for y: float in [window.z, window.w]:
		JunkyardMeshes.box(props, Vector3(x1, FLOOR_Y + y, (SHACK_WINDOW.x + SHACK_WINDOW.y) * 0.5),
			Vector3(0.26, 0.1, SHACK_WINDOW.y - SHACK_WINDOW.x + 0.2), wood)
	JunkyardMeshes.box(props, Vector3((SHACK_DOOR.x + SHACK_DOOR.y) * 0.5, FLOOR_Y + 2.85, z0 - 0.08),
		Vector3(2.2, 0.55, 0.06), JunkyardMeshes.CREAM)
	_label("OfficeSign", "OFFICE", Vector3((SHACK_DOOR.x + SHACK_DOOR.y) * 0.5, FLOOR_Y + 2.85, z0 - 0.12), PI, 48, 0.008)
	# Inside: a shelf of junk, a filing cabinet, a till and a bulb.
	var shelf := Vector3(x0 + 2.4, FLOOR_Y, z1 - 0.38)
	for side: float in [-1.4, 1.4]:
		JunkyardMeshes.box(props, shelf + Vector3(side, 0.9, 0), Vector3(0.08, 1.8, 0.42), wood.darkened(0.2))
	for y: float in [0.35, 0.95, 1.55]:
		JunkyardMeshes.box(props, shelf + Vector3(0, y, 0), Vector3(2.9, 0.05, 0.42), wood)
		for i in 2:
			var variant: int = [2, 3, 4, 5][_rng.randi() % 4]
			var spot := shelf + Vector3(-0.8 + i * 1.3 + _rng.randf_range(-0.2, 0.2), y + 0.03, 0)
			_add_instance("Junk%d" % variant, JunkyardMeshes.junk_part(variant),
				Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.3, 0.3)).scaled(Vector3.ONE * 0.45), spot), detail_range)
	_collide_box(shelf + Vector3(0, 0.9, 0), Vector3(2.9, 1.8, 0.42))
	JunkyardMeshes.box(props, Vector3(x0 + 0.4, FLOOR_Y + 0.65, z0 + 0.5), Vector3(0.5, 1.3, 0.6), Color(0.55, 0.57, 0.58, 0.4))
	_collide_box(Vector3(x0 + 0.4, FLOOR_Y + 0.65, z0 + 0.5), Vector3(0.5, 1.3, 0.6))
	var counter := get_parent().get_node_or_null(^"Counter") as Node3D if get_parent() else null
	if counter != null:
		var desk := counter.position + Vector3(-0.6, 1.05, 0)
		JunkyardMeshes.box(props, desk + Vector3(0, 0.13, -0.55), Vector3(0.38, 0.26, 0.34), Color(0.3, 0.3, 0.32, 0.3))
		JunkyardMeshes.box(props, desk + Vector3(0, 0.03, 0.4), Vector3(0.3, 0.05, 0.4), CREAM_PAPER)
	var bulb := Vector3((x0 + x1) * 0.5, FLOOR_Y + SHACK_LOW - 0.15, (z0 + z1) * 0.5)
	JunkyardMeshes.rod(props, bulb, bulb + Vector3(0, 0.3, 0), 0.015, JunkyardMeshes.DARK, 4)
	var room := OmniLight3D.new()
	room.name = "OfficeLight"
	room.position = bulb - Vector3(0, 0.1, 0)
	room.omni_range = 6.5
	room.light_energy = 0.9
	room.light_color = Color(1.0, 0.86, 0.66)
	room.distance_fade_enabled = true
	room.distance_fade_begin = 60.0
	room.distance_fade_length = 20.0
	add_child(room)


## One shack wall: sheets outside and inside, holes for `openings`, collision.
func _shack_wall(sheets: SurfaceTool, props: SurfaceTool, from: Vector3, to: Vector3,
		normal: Vector3, openings: Array, color: Color) -> void:
	var length := from.distance_to(to)
	var u := (to - from) / length
	var height_at := func(point: Vector3) -> float:
		var t := clampf((point.x - SHACK.position.x) / SHACK.size.x, 0.0, 1.0)
		return lerpf(SHACK_LOW, SHACK_HIGH, t)
	# Cut points: every sheet edge and every opening edge.
	var cuts: Array[float] = [0.0, length]
	var at := 0.0
	while at < length:
		at += 0.9
		if at < length - 0.2:
			cuts.append(at)
	for hole: Vector4 in openings:
		cuts.append(hole.x)
		cuts.append(hole.y)
	cuts.sort()
	for i in cuts.size() - 1:
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		if b - a < 0.02:
			continue
		var mid := from + u * ((a + b) * 0.5)
		var top: float = height_at.call(mid)
		var spans: Array[Vector2] = [Vector2(0.0, top)]
		for hole: Vector4 in openings:
			if a >= hole.x - 0.001 and b <= hole.y + 0.001:
				spans = [Vector2(0.0, hole.z), Vector2(hole.w, top)]
		var tone: Color = color.darkened(0.08 * float(int(a / 0.9) % 2))
		for span: Vector2 in spans:
			if span.y - span.x < 0.05:
				continue
			var base := from + u * a + Vector3.UP * (FLOOR_Y + span.x)
			JunkyardMeshes.sheet(sheets, base, u, Vector3.UP, normal, b - a, span.y - span.x, tone)
			JunkyardMeshes.sheet(sheets, base - normal * 0.1 + u * (b - a), -u, Vector3.UP, -normal, b - a,
				span.y - span.x, tone.lightened(0.1), 0.0, 0.03)
			var center := from + u * ((a + b) * 0.5) - normal * 0.05
			center.y = FLOOR_Y + (span.x + span.y) * 0.5
			var size := Vector3(absf(u.x) * (b - a) + absf(normal.x) * 0.14, span.y - span.x,
				absf(u.z) * (b - a) + absf(normal.z) * 0.14)
			_collide_box(center, size, 0.0, false)
	footprints.append(SHACK.grow(0.1))


# --- lamps -----------------------------------------------------------------


func _build_lamps(st: SurfaceTool) -> void:
	# Floodlights on the wall tops, pointing into the yard, and one over the door.
	var mounts: Array = [
		[Vector3(2.0, WALL_TOP, INNER_Z), Vector3.FORWARD],
		[Vector3(22.0, WALL_TOP, INNER_Z), Vector3.FORWARD],
		[Vector3(2.0, WALL_TOP, -INNER_Z), Vector3.BACK],
		[Vector3(22.0, WALL_TOP, -INNER_Z), Vector3.BACK],
		[Vector3(INNER_X, WALL_TOP, 12.5), Vector3.LEFT],
		[Vector3(INNER_X, WALL_TOP, -12.5), Vector3.LEFT],
	]
	for mount: Array in mounts:
		var at: Vector3 = mount[0]
		var facing: Vector3 = mount[1]
		var head := at + facing * 0.9 + Vector3.UP * 0.9
		JunkyardMeshes.rod(st, at + Vector3.UP * 0.2, head, 0.06, JunkyardMeshes.DARK, 4)
		JunkyardMeshes.box(st, head, Vector3(0.7, 0.45, 0.7), JunkyardMeshes.IRON)
		_lamp(head - Vector3.UP * 0.26 + facing * 0.05, head + facing * 12.0 - Vector3.UP * 9.0, 30.0, 6.0)
	var porch := Vector3((SHACK_DOOR.x + SHACK_DOOR.y) * 0.5, FLOOR_Y + 2.55, SHACK.position.y - 0.25)
	JunkyardMeshes.box(st, porch, Vector3(0.3, 0.12, 0.3), JunkyardMeshes.IRON)
	_lamp(porch - Vector3.UP * 0.08, porch + Vector3(0, -2.5, -1.5), 9.0, 2.0)


func _lamp(at: Vector3, aim: Vector3, reach: float, energy: float) -> void:
	var lens := MeshInstance3D.new()
	var lens_mesh := BoxMesh.new()
	lens_mesh.size = Vector3(0.5, 0.05, 0.5)
	lens_mesh.material = _lens
	lens.mesh = lens_mesh
	lens.position = at
	lens.name = "LampLens%d" % lamps.size()
	add_child(lens)
	var light := SpotLight3D.new()
	light.name = "Lamp%d" % lamps.size()
	var start := at - Vector3.UP * 0.05
	light.transform = Transform3D(Basis.looking_at(aim - start, Vector3.UP), start)
	add_child(light)
	light.spot_range = reach
	light.spot_angle = 52.0
	light.spot_attenuation = 0.8
	light.light_energy = energy
	light.light_color = Color(1.0, 0.84, 0.62)
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 160.0
	light.distance_fade_length = 40.0
	light.visible = false
	lamps.append(light)


# --- small junk ------------------------------------------------------------


func _scatter_tires() -> void:
	var count := _rng.randi_range(9, 14)
	for i in count:
		var spot: Variant = _free_spot(0.45)
		if spot == null:
			continue
		var stack := _rng.randi_range(1, 6)
		var at: Vector3 = spot
		for level in stack:
			var jitter := Vector3(_rng.randf_range(-0.05, 0.05), 0, _rng.randf_range(-0.05, 0.05))
			_add_instance("Tires", JunkyardMeshes.tire(),
				Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), at + jitter + Vector3.UP * (0.26 * level)), prop_range)
		_collide_cylinder(at, 0.38, 0.26 * stack)


func _scatter_barrels() -> void:
	var groups := _rng.randi_range(5, 8)
	for g in groups:
		var spot: Variant = _free_spot(1.0)
		if spot == null:
			continue
		var center: Vector3 = spot
		for i in _rng.randi_range(1, 4):
			var offset := Vector3(_rng.randf_range(-0.55, 0.55), 0, _rng.randf_range(-0.55, 0.55))
			var at := center + offset
			var color: Color = BARREL_COLORS[_rng.randi() % BARREL_COLORS.size()]
			var lying := _rng.randf() < 0.2
			var basis := Basis(Vector3.UP, _rng.randf() * TAU)
			if lying:
				basis = basis * Basis(Vector3.RIGHT, PI * 0.5)
			# Turn around the barrel's middle so a lying one rests on its side.
			var middle := at + Vector3.UP * (0.29 if lying else 0.45)
			_add_instance("Barrel%d" % BARREL_COLORS.find(color), IslandMeshes.barrel(color),
				Transform3D(basis, middle - basis * Vector3(0, 0.45, 0)), prop_range)
		_collide_cylinder(center, 0.95, 0.9)


func _scatter_junk() -> void:
	var count := _rng.randi_range(22, 32)
	for i in count:
		var region := _random_region()
		var at := Vector3(_rng.randf_range(region.position.x + 0.5, region.end.x - 0.5), FLOOR_Y,
			_rng.randf_range(region.position.y + 0.5, region.end.y - 0.5))
		var variant := _rng.randi() % 6
		_add_instance("Junk%d" % variant, JunkyardMeshes.junk_part(variant),
			Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), at), detail_range)


func _scatter_oil() -> void:
	var spots: Array[Vector3] = []
	var yard := get_parent() as Junkyard
	if yard != null:
		for marker: Node in yard.get_node(^"Bays").get_children():
			if marker is Node3D and _rng.randf() < 0.8:
				spots.append((marker as Node3D).position + Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-1.2, 1.2)))
	for i in _rng.randi_range(7, 11):
		spots.append(Vector3(_rng.randf_range(-4.0, 29.0), FLOOR_Y, _rng.randf_range(-40.0, 40.0)))
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/world/junkyard/oil_stain.gdshader")
	for i in spots.size():
		var at := spots[i]
		if SHACK.grow(0.3).has_point(Vector2(at.x, at.z)):
			continue
		at.y = FLOOR_Y + 0.012 + 0.0015 * i
		var scale := _rng.randf_range(1.2, 3.2)
		_add_instance("Oil", plane, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(scale, 1, scale * _rng.randf_range(0.6, 1.0))), at),
			detail_range + 30.0, material)


## A spot with `radius` of room in a junk region, clear of everything placed.
func _free_spot(radius: float) -> Variant:
	for attempt in 30:
		var region := _random_region()
		if minf(region.size.x, region.size.y) < (radius + 0.2) * 2.0:
			continue
		var at := Vector2(_rng.randf_range(region.position.x + radius + 0.2, region.end.x - radius - 0.2),
			_rng.randf_range(region.position.y + radius + 0.2, region.end.y - radius - 0.2))
		var rect := Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0).grow(0.25)
		var free := true
		for taken: Rect2 in footprints:
			if taken.intersects(rect):
				free = false
				break
		if free:
			return Vector3(at.x, FLOOR_Y, at.y)
	return null


func _random_region() -> Rect2:
	var regions: Array[Rect2] = [NORTH_STRIP, SOUTH_STRIP, NORTH_CORNER, SOUTH_CORNER, FRONT_STRIP]
	return regions[_rng.randi() % regions.size()]


# --- helpers ---------------------------------------------------------------


func _pick_wrecks() -> void:
	_wreck_keys.clear()
	var size := Vector3.ZERO
	for i in 5:
		var key := Vector3i(_rng.randi_range(0, 2), _rng.randi_range(0, 3), _rng.randi_range(0, 5))
		if key in _wreck_keys:
			continue
		_wreck_keys.append(key)
		var bounds := SalvageMeshes.wreck(key.x, key.y, key.z).get_aabb()
		size = Vector3(maxf(size.x, bounds.size.x), maxf(size.y, bounds.size.y), maxf(size.z, bounds.size.z))
	_wreck_size = size


func _wreck_name(key: Vector3i) -> String:
	return "Wreck%d%d%d" % [key.x, key.y, key.z]


func _add_instance(key: String, mesh: Mesh, placed: Transform3D, range_end: float, material: Material = null) -> void:
	if not _instances.has(key):
		_instances[key] = {"mesh": mesh, "transforms": [], "range": range_end, "material": material}
	(_instances[key]["transforms"] as Array).append(placed)


func _flush_instances() -> void:
	for key: String in _instances:
		var entry: Dictionary = _instances[key]
		var transforms: Array = entry["transforms"]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = entry["mesh"]
		multimesh.instance_count = transforms.size()
		for i in transforms.size():
			multimesh.set_instance_transform(i, transforms[i])
		var node := MultiMeshInstance3D.new()
		node.name = key
		node.multimesh = multimesh
		var wreck := key.begins_with("Wreck")
		node.material_override = entry["material"] if entry["material"] != null else (SalvageMeshes.material() if wreck else _sheet_material)
		node.set_instance_shader_parameter(&"corrosion_seed", float((resolved_seed + key.hash()) % 17))
		node.visibility_range_end = entry["range"]
		node.visibility_range_end_margin = float(entry["range"]) * 0.1
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if key == "Oil" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(node)
		instance_counts[key] = transforms.size()
	_instances.clear()


func _add_mesh(mesh_name: String, mesh: ArrayMesh, range_end: float) -> void:
	var node := MeshInstance3D.new()
	node.name = mesh_name
	node.mesh = mesh
	node.material_override = _sheet_material
	node.visibility_range_end = range_end
	add_child(node)


func _collide_box(center: Vector3, size: Vector3, yaw: float = 0.0, record: bool = true) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.transform = Transform3D(Basis(Vector3.UP, yaw), center)
	_body.add_child(shape)
	if record:
		var c := absf(cos(yaw))
		var s := absf(sin(yaw))
		var half := Vector2(c * size.x + s * size.z, s * size.x + c * size.z) * 0.5
		footprints.append(Rect2(Vector2(center.x, center.z) - half, half * 2.0))


func _collide_cylinder(base: Vector3, radius: float, height: float) -> void:
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = height
	var shape := CollisionShape3D.new()
	shape.shape = cylinder
	shape.position = base + Vector3.UP * (height * 0.5)
	_body.add_child(shape)
	footprints.append(Rect2(Vector2(base.x - radius, base.z - radius), Vector2(radius, radius) * 2.0))
