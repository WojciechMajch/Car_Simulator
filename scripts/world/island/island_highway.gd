class_name IslandHighway
extends Node3D
## Dresses the abandoned highway: the broken lane markings, the damaged
## guardrails, the cracks and debris, the abandoned vehicles, two roadside ruins,
## the sealed tunnel portal at the central mountain and the broken end at the
## western cliff.
##
## The road surface itself and its carved bench belong to `IslandRoads` and
## `IslandHeightfield`; this node only adds the things that make the road read as
## forty years abandoned. The tunnel is deliberately closed: gates, barriers and
## rubble block it, and nothing here opens it.

var heightfield: IslandHeightfield

@export var world_seed: int = 424242

@export_group("Markings")
var marking_width: float = 0.18
var dash_length: float = 3.4
var dash_gap: float = 9.0
## Chance that a dash is missing, as a stand-in for worn and broken paint.
@export_range(0.0, 0.9) var missing_dash_chance: float = 0.28
## Height of the paint above the ground, in metres. Low enough to read as paint,
## high enough to stay clear of the asphalt ribbon under it.
var marking_lift: float = 0.08

@export_group("Guardrail")
var rail_height: float = 0.78
var rail_thickness: float = 0.16
var post_size: float = 0.12
var post_spacing: float = 8.0
## Chance that a whole rail run is missing, leaving the posts bent and bare.
@export_range(0.0, 0.9) var broken_rail_chance: float = 0.18
## A rail is built beside a drop of more than this many metres.
@export var rail_drop: float = 4.0
## ...on the outside of bends tighter than this radius, in metres.
@export var rail_bend_radius: float = 220.0
## ...and over this many metres before the tunnel.
@export var rail_tunnel_approach: float = 90.0
## Rail segments in a run before a gap, and how many segments the gap is.
@export var rail_run_segments: int = 7
@export var rail_gap_segments: int = 2
## Length of the sloped piece that ends a run, in metres.
var rail_end_length: float = 3.0

@export_group("Debris")
var debris_count: int = 110
var crack_count: int = 150

@export_group("Look")
var asphalt_color: Color = Color(0.17, 0.17, 0.18)
var marking_color: Color = Color(0.96, 0.94, 0.86)
var rail_color: Color = Color(0.8, 0.76, 0.68)
var concrete_color: Color = Color(0.84, 0.79, 0.7)
var rusty_color: Color = Color(0.68, 0.33, 0.2)
var dark_color: Color = Color(0.05, 0.05, 0.07)
var warning_color: Color = Color(0.98, 0.76, 0.2)
var rock_color: Color = Color(0.7, 0.46, 0.36)

var _rng := RandomNumberGenerator.new()
var _road: Dictionary = {}

var _marking: StandardMaterial3D
var _rail: StandardMaterial3D
var _concrete: StandardMaterial3D
var _rusty: StandardMaterial3D
var _dark: StandardMaterial3D
var _warning: StandardMaterial3D
var _rock: StandardMaterial3D


func build(field: IslandHeightfield) -> void:
	if field == null:
		push_error("IslandHighway: no height field.")
		return

	heightfield = field
	_rng.seed = world_seed
	_init_materials()

	for road: Dictionary in field.roads:
		if road["paved"]:
			_road = road
			break

	if _road.is_empty():
		push_warning("IslandHighway: no paved road in the height field.")
		return

	var points: PackedVector3Array = _road["points"]
	var width: float = _road["width"]

	_build_centre_line(points)
	_build_edge_lines(points, width)
	_build_guardrails(points, width)
	_build_cracks(points, width)
	_build_debris(points, width)
	_build_wrecks(points, width)
	_build_fuel_ruin(points, width, 0.34)
	_build_shed_ruin(points, width, 0.66)
	_build_tunnel(points)
	_build_cliff_end(points, width)


func _init_materials() -> void:
	_marking = _make_material(marking_color, 0.85)
	_rail = _make_material(rail_color, 0.6, true)
	_concrete = _make_material(concrete_color, 0.95)
	_rusty = _make_material(rusty_color, 0.8, true)
	_dark = _make_material(dark_color, 1.0)
	_warning = _make_material(warning_color, 0.8)
	_rock = _make_material(rock_color, 0.98)


## A toon-shaded prop material (see `IslandMaterials.prop`).
func _make_material(color: Color, roughness: float, metallic: bool = false) -> StandardMaterial3D:
	return IslandMaterials.prop(color, roughness, 0.55 if metallic else 0.0)


func _build_centre_line(points: PackedVector3Array) -> void:
	_add_dashes(points, 0.0, dash_length, dash_gap, marking_width, _marking, missing_dash_chance)


func _build_edge_lines(points: PackedVector3Array, width: float) -> void:
	var offset := width * 0.5 - 1.1
	for side: float in [-1.0, 1.0]:
		_add_dashes(points, side * offset, 11.0, 1.6, marking_width * 0.9, _marking, 0.32)


## Walks the road and lays short painted strips, skipping some so the line reads
## as worn and broken rather than freshly stencilled.
func _add_dashes(
	points: PackedVector3Array,
	offset: float,
	dash: float,
	gap: float,
	width: float,
	material: Material,
	missing_chance: float
) -> void:
	var transforms: Array[Transform3D] = []
	var period := dash + gap
	var travelled := 0.0
	var current_dash := -1
	var dash_present := false

	for index in range(points.size() - 1):
		var a := points[index]
		var b := points[index + 1]
		var flat := Vector2(b.x - a.x, b.z - a.z)
		var length := flat.length()
		if length < 0.05:
			continue

		var direction := Vector3(flat.x, 0.0, flat.y) / length
		var lateral := Vector3(-direction.z, 0.0, direction.x)
		var local := 0.0
		while local < length:
			if fmod(travelled + local, period) < dash:
				# A dash is laid as 1 m pieces, each pitched to the ground under
				# it, so a long line follows a grade instead of a single flat bar
				# whose ends dip into the asphalt. Whether paint is missing is
				# decided once per dash, as before.
				var dash_index := int(floor((travelled + local) / period))
				if dash_index != current_dash:
					current_dash = dash_index
					dash_present = _rng.randf() >= missing_chance
				if dash_present:
					var center := a.lerp(b, local / length) + lateral * offset
					var back := center - direction * 0.5
					var front := center + direction * 0.5
					back.y = heightfield.get_surface_height(back.x, back.z)
					front.y = heightfield.get_surface_height(front.x, front.z)
					center.y = maxf(back.y, front.y) + marking_lift
					var pitch := atan2(front.y - back.y, 1.0)
					var basis := Basis(Vector3.UP, atan2(direction.x, direction.z))
					basis = basis * Basis(Vector3.RIGHT, -pitch)
					transforms.append(Transform3D(basis, center))
			local += 1.0

		travelled += length

	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, 0.02, 1.02)
	_add_multimesh("Markings%d" % int(offset * 10.0), mesh, material, transforms)


## Guardrails stand only where a car needs them: beside a drop of more than
## `rail_drop` metres, on the outside of a tight bend, and on the approach to the
## tunnel. Everywhere else the road is open, so a car can leave it for the
## desert. Each run is broken by a gap every `rail_run_segments` segments and
## ends in a rail sloping down into the ground instead of a blunt end.
##
## The random sequence is consumed exactly as before for every segment, kept or
## not, because the same generator then places the debris, which has collision.
func _build_guardrails(points: PackedVector3Array, width: float) -> void:
	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(rail_thickness, rail_height, post_spacing - 0.4)
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(post_size, rail_height + 0.15, post_size)
	var end_mesh := BoxMesh.new()
	end_mesh.size = Vector3(rail_thickness, rail_height, rail_end_length)
	var end_pitch := atan2(rail_height, rail_end_length)

	var kept_total := 0
	for side: float in [-1.0, 1.0]:
		var keep := _rail_plan(points, width, side)
		var transforms: Array[Transform3D] = []
		var ends: Array[Transform3D] = []
		var posts: Array[Transform3D] = []
		var travelled := 0.0
		var runway := 0.0

		for index in range(points.size() - 1):
			var a := points[index]
			var b := points[index + 1]
			var flat := Vector2(b.x - a.x, b.z - a.z)
			var length := flat.length()
			if length < 0.05:
				continue

			var direction := Vector3(flat.x, 0.0, flat.y) / length
			var lateral := Vector3(-direction.z, 0.0, direction.x)
			var center := a.lerp(b, 0.5) + lateral * side * (width * 0.5 + 0.4)
			center.y = (a.y + b.y) * 0.5 + rail_height * 0.5
			var yaw := atan2(direction.x, direction.z)

			runway += length
			var intact := _rng.randf() >= broken_rail_chance
			if intact and runway >= post_spacing:
				runway = 0.0
				var tilt := _rng.randf_range(-0.22, 0.22) if _rng.randf() < 0.18 else 0.0
				if keep[index]:
					var basis := Basis(Vector3.UP, yaw).rotated(Vector3.FORWARD, tilt)
					transforms.append(Transform3D(basis, center))

			var post_center := a + lateral * side * (width * 0.5 + 0.4)
			post_center.y = a.y + rail_height * 0.5
			if _rng.randf() > 0.25:
				var lean := _rng.randf_range(-0.3, 0.3)
				if keep[index]:
					posts.append(Transform3D(
						Basis(Vector3.UP, yaw).rotated(Vector3.FORWARD, lean),
						post_center
					))

			# Sloped ends where a run starts or stops.
			var starts := keep[index] and (index == 0 or not keep[index - 1])
			var stops := keep[index] and (index + 1 >= keep.size() or not keep[index + 1])
			var half_rail := (post_spacing - 0.4) * 0.5
			for is_start: bool in [true, false]:
				if (is_start and not starts) or (not is_start and not stops):
					continue
				var outward := -direction if is_start else direction
				var joint := center + outward * half_rail
				var end_center := joint + outward * rail_end_length * 0.5
				end_center.y = center.y - sin(end_pitch) * rail_end_length * 0.5
				# Local +Z runs away from the rail; tip it so that end meets the ground.
				var end_basis := Basis(Vector3.UP, atan2(outward.x, outward.z))
				end_basis = end_basis * Basis(Vector3.RIGHT, end_pitch)
				ends.append(Transform3D(end_basis, end_center))

			travelled += length

		kept_total += transforms.size()
		_add_multimesh("Guardrail%d" % int(side), rail_mesh, _rail, transforms)
		_add_multimesh("GuardrailEnds%d" % int(side), end_mesh, _rail, ends)
		_add_multimesh("GuardrailPosts%d" % int(side), post_mesh, _rail, posts)

		# The rails were drawn, not built: a MultiMesh has no collision at all, so
		# the car went through them. The drawn rail triangles, ends included,
		# become one concave shape per side. Rails that are not built have no
		# collision either.
		var rail_triangles := IslandCollision.instance_triangles(rail_mesh, transforms)
		rail_triangles.append_array(IslandCollision.instance_triangles(end_mesh, ends))
		IslandCollision.add_trimesh(self, "GuardrailCollision%d" % int(side), rail_triangles)

	print("[IslandHighway] guardrail segments: %d (of %d road segments per side)" % [
		kept_total, points.size() - 1,
	])


## Which segments of the road carry a rail on `side`, as one flag per segment.
func _rail_plan(points: PackedVector3Array, width: float, side: float) -> Array[bool]:
	var count := points.size() - 1
	var need: Array[bool] = []
	need.resize(count)
	need.fill(false)

	var total := 0.0
	var along := PackedFloat32Array()
	along.resize(points.size())
	for index in range(1, points.size()):
		total += Vector2(points[index].x - points[index - 1].x, points[index].z - points[index - 1].z).length()
		along[index] = total

	for index in count:
		var a := points[index]
		var b := points[index + 1]
		var direction := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
		var lateral := Vector3(-direction.z, 0.0, direction.x) * side
		var road_height := (a.y + b.y) * 0.5
		var mid := a.lerp(b, 0.5)

		# A drop beside the road.
		for reach: float in [8.0, 14.0, 20.0, 26.0, 32.0]:
			var probe := mid + lateral * (width * 0.5 + reach)
			if road_height - heightfield.get_surface_height(probe.x, probe.z) > rail_drop:
				need[index] = true
				break

		# The outside of a tight bend.
		var before := points[maxi(index - 4, 0)]
		var after := points[mini(index + 5, points.size() - 1)]
		var heading_in := Vector3(a.x - before.x, 0.0, a.z - before.z)
		var heading_out := Vector3(after.x - b.x, 0.0, after.z - b.z)
		if heading_in.length() > 1.0 and heading_out.length() > 1.0:
			heading_in = heading_in.normalized()
			heading_out = heading_out.normalized()
			var turn := heading_in.angle_to(heading_out)
			var span := along[mini(index + 5, points.size() - 1)] - along[maxi(index - 4, 0)]
			if turn > 0.01 and span / turn < rail_bend_radius:
				if lateral.dot(heading_out - heading_in) < 0.0:
					need[index] = true

		# The approach to the tunnel at the end of the road.
		if total - along[index] < rail_tunnel_approach:
			need[index] = true

	# Close one-segment holes, then drop lone pieces.
	for index in range(1, count - 1):
		if not need[index] and need[index - 1] and need[index + 1]:
			need[index] = true
	var keep: Array[bool] = need.duplicate()
	var run_start := -1
	for index in count + 1:
		var on := index < count and need[index]
		if on and run_start < 0:
			run_start = index
		elif not on and run_start >= 0:
			if index - run_start < 3:
				for k in range(run_start, index):
					keep[k] = false
			else:
				# Leave a gap every `rail_run_segments` segments.
				var position := 0
				for k in range(run_start, index):
					if position % (rail_run_segments + rail_gap_segments) >= rail_run_segments:
						keep[k] = false
					position += 1
			run_start = -1

	return keep


func _build_cracks(points: PackedVector3Array, width: float) -> void:
	var transforms: Array[Transform3D] = []
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.0, 0.02, 0.14)

	for index in crack_count:
		var t := _rng.randf_range(0.02, 0.96)
		var position := _point_at(points, t)
		var direction := _direction_at(points, t)
		var lateral := Vector3(-direction.z, 0.0, direction.x)
		var offset := _rng.randf_range(-width * 0.42, width * 0.42)
		position += lateral * offset
		position.y = heightfield.get_surface_height(position.x, position.z) + marking_lift + 0.006
		var yaw := atan2(direction.x, direction.z) + _rng.randf_range(-0.6, 0.6)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(
			_rng.randf_range(1.2, 5.0), 1.0, _rng.randf_range(0.7, 1.6)
		))
		transforms.append(Transform3D(basis, position))

	_add_multimesh("Cracks", mesh, _dark, transforms)


func _build_debris(points: PackedVector3Array, width: float) -> void:
	var rubble := SphereMesh.new()
	rubble.radius = 0.55
	rubble.height = 0.8
	rubble.radial_segments = 5
	rubble.rings = 3

	var block := BoxMesh.new()
	block.size = Vector3(1.4, 0.7, 1.0)

	var rock_transforms: Array[Transform3D] = []
	var block_transforms: Array[Transform3D] = []

	for index in debris_count:
		var t := _rng.randf_range(0.01, 0.98)
		var position := _point_at(points, t)
		var direction := _direction_at(points, t)
		var lateral := Vector3(-direction.z, 0.0, direction.x)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var offset := _rng.randf_range(width * 0.32, width * 0.62) * side
		position += lateral * offset
		position.y = heightfield.get_surface_height(position.x, position.z) + 0.2
		var scale_value := _rng.randf_range(0.5, 1.7)
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(
			Vector3(scale_value, scale_value * _rng.randf_range(0.6, 1.1), scale_value)
		)
		var transform := Transform3D(basis, position)
		if _rng.randf() < 0.35:
			block_transforms.append(transform)
		else:
			rock_transforms.append(transform)

	_add_multimesh("DebrisRocks", rubble, _rock, rock_transforms)
	_add_multimesh("DebrisBlocks", block, _concrete, block_transforms)

	var debris_triangles := IslandCollision.instance_triangles(rubble, rock_transforms)
	debris_triangles.append_array(IslandCollision.instance_triangles(block, block_transforms))
	IslandCollision.add_trimesh(self, "DebrisCollision", debris_triangles)


## Three abandoned cars: one on its wheels, one on its side against the shoulder
## and one burned out in the middle of the eastbound lane.
func _build_wrecks(points: PackedVector3Array, width: float) -> void:
	_build_wreck(points, width, 0.18, -1.0, 0.0)
	_build_wreck(points, width, 0.51, 1.0, deg_to_rad(16.0))
	_build_wreck(points, width, 0.82, -1.0, deg_to_rad(-9.0))


func _build_wreck(
	points: PackedVector3Array,
	width: float,
	t: float,
	side: float,
	roll: float
) -> void:
	var position := _point_at(points, t)
	var direction := _direction_at(points, t)
	var lateral := Vector3(-direction.z, 0.0, direction.x)
	position += lateral * side * width * 0.3
	position.y = heightfield.get_surface_height(position.x, position.z) + 0.35

	var wreck := Node3D.new()
	wreck.position = position
	wreck.rotation = Vector3(0.0, atan2(direction.x, direction.z), roll)
	add_child(wreck)

	var body := BoxMesh.new()
	body.size = Vector3(1.9, 0.7, 4.4)
	_add_mesh(wreck, body, _rusty, Vector3(0.0, 0.35, 0.0))

	var cabin := BoxMesh.new()
	cabin.size = Vector3(1.7, 0.6, 2.0)
	_add_mesh(wreck, cabin, _rusty, Vector3(0.0, 0.95, -0.2))

	var wheel := CylinderMesh.new()
	wheel.top_radius = 0.36
	wheel.bottom_radius = 0.36
	wheel.height = 0.24
	wheel.radial_segments = 8

	for x: float in [-0.95, 0.95]:
		for z: float in [-1.45, 1.55]:
			var instance := _add_mesh(wreck, wheel, _dark, Vector3(x, 0.02, z))
			instance.rotation = Vector3(0.0, 0.0, PI * 0.5)

	var collider := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.5, 4.5)
	shape.shape = box
	shape.position = Vector3(0.0, 0.7, 0.0)
	collider.add_child(shape)
	wreck.add_child(collider)


## The abandoned gas station beside the highway: a cracked forecourt, a faded
## red-and-white canopy on four pillars (one buckled), two pump islands, a shop
## with blind windows and a sagging roof edge, and a tall price sign at the road.
## Built with its own random generator, so nothing else on the highway moves.
func _build_fuel_ruin(points: PackedVector3Array, width: float, t: float) -> void:
	var position := _point_at(points, t)
	var direction := _direction_at(points, t)
	var lateral := Vector3(-direction.z, 0.0, direction.x)
	var yaw := atan2(direction.x, direction.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 404

	var ruin := Node3D.new()
	ruin.name = "GasStation"
	ruin.position = position + lateral * (width * 0.5 + 15.0)
	# The forecourt is built at the height of its own ground, not of the road
	# centreline it was measured from, so it sits in the shoulder instead of
	# floating over it.
	ruin.position.y = heightfield.get_surface_height(ruin.position.x, ruin.position.z)
	ruin.rotation.y = yaw
	add_child(ruin)

	var red := _make_material(Color(0.72, 0.27, 0.21), 0.85)
	var white := _make_material(Color(0.9, 0.86, 0.78), 0.9)
	var glass := _make_material(Color(0.16, 0.18, 0.2), 0.3)

	# Forecourt with darker cracked patches.
	var pad := BoxMesh.new()
	pad.size = Vector3(24.0, 0.3, 16.0)
	_add_mesh(ruin, pad, _concrete, Vector3(0.0, 0.1, 0.0))
	for index in 7:
		var patch := BoxMesh.new()
		patch.size = Vector3(rng.randf_range(1.5, 4.0), 0.02, rng.randf_range(1.0, 3.0))
		var piece := _add_mesh(ruin, patch, _dark, Vector3(rng.randf_range(-10.0, 10.0), 0.26, rng.randf_range(-7.0, 7.0)))
		piece.rotation.y = rng.randf_range(0.0, PI)
		piece.transparency = 0.6

	# Canopy: four pillars, a white roof and a red fascia; one pillar buckled.
	var pillar := BoxMesh.new()
	pillar.size = Vector3(0.6, 4.8, 0.6)
	for x: float in [-6.5, 6.5]:
		for z: float in [-3.8, 3.8]:
			var instance := _add_mesh(ruin, pillar, white, Vector3(x, 2.4, z))
			if x > 0.0 and z > 0.0:
				instance.rotation = Vector3(deg_to_rad(9.0), 0.0, deg_to_rad(-7.0))
	var canopy := Node3D.new()
	canopy.position = Vector3(0.0, 5.1, 0.0)
	canopy.rotation = Vector3(0.0, 0.0, deg_to_rad(3.5))
	ruin.add_child(canopy)
	var roof := BoxMesh.new()
	roof.size = Vector3(16.0, 0.4, 10.5)
	_add_mesh(canopy, roof, white, Vector3.ZERO)
	var fascia := BoxMesh.new()
	fascia.size = Vector3(16.3, 0.7, 10.8)
	_add_mesh(canopy, fascia, red, Vector3(0.0, -0.35, 0.0))

	# Two pump islands, each with two pumps; one pump has fallen over.
	var island := BoxMesh.new()
	island.size = Vector3(1.4, 0.25, 4.2)
	var pump := BoxMesh.new()
	pump.size = Vector3(0.8, 1.6, 0.6)
	var pump_top := BoxMesh.new()
	pump_top.size = Vector3(0.84, 0.3, 0.64)
	var display := BoxMesh.new()
	display.size = Vector3(0.6, 0.35, 0.02)
	for x: float in [-3.0, 3.0]:
		_add_mesh(ruin, island, _concrete, Vector3(x, 0.37, 0.0))
		for z: float in [-1.2, 1.2]:
			var fallen := x > 0.0 and z > 0.0
			var holder := Node3D.new()
			holder.position = Vector3(x, 0.5, z)
			if fallen:
				holder.position = Vector3(x + 1.3, 0.55, z)
				holder.rotation = Vector3(0.0, 0.4, deg_to_rad(-90.0))
			ruin.add_child(holder)
			_add_mesh(holder, pump, red, Vector3(0.0, 0.8, 0.0))
			_add_mesh(holder, pump_top, white, Vector3(0.0, 1.75, 0.0))
			_add_mesh(holder, display, glass, Vector3(0.0, 1.2, 0.31))

	# The shop behind the canopy: blind windows, a door hole, a sagging roof edge.
	var shop := BoxMesh.new()
	shop.size = Vector3(10.0, 3.8, 6.5)
	_add_mesh(ruin, shop, white, Vector3(-13.5, 1.9, 0.0))
	var shop_band := BoxMesh.new()
	shop_band.size = Vector3(10.2, 0.6, 6.7)
	_add_mesh(ruin, shop_band, red, Vector3(-13.5, 3.6, 0.0))
	var window := BoxMesh.new()
	window.size = Vector3(0.05, 1.5, 2.2)
	for z: float in [-2.0, 2.0]:
		_add_mesh(ruin, window, glass, Vector3(-8.47, 1.9, z))
	var door := BoxMesh.new()
	door.size = Vector3(0.05, 2.3, 1.1)
	_add_mesh(ruin, door, _dark, Vector3(-8.47, 1.3, 0.0))
	var awning := BoxMesh.new()
	awning.size = Vector3(1.6, 0.12, 6.4)
	var hang := _add_mesh(ruin, awning, _rusty, Vector3(-7.8, 2.9, 0.0))
	hang.rotation = Vector3(deg_to_rad(6.0), 0.0, deg_to_rad(-14.0))
	_add_label(ruin, "GAS  ·  FOOD", Vector3(-8.4, 3.6, 0.0), 96, 0.012, Color(0.98, 0.95, 0.88), PI * 0.5)

	# Tall price sign at the road edge, leaning a little.
	var sign_node := Node3D.new()
	sign_node.position = Vector3(8.0, 0.0, 9.5)
	sign_node.rotation = Vector3(0.0, -PI * 0.5, deg_to_rad(4.0))
	ruin.add_child(sign_node)
	var pole := BoxMesh.new()
	pole.size = Vector3(0.35, 8.0, 0.35)
	_add_mesh(sign_node, pole, _rusty, Vector3(0.0, 4.0, 0.0))
	var board := BoxMesh.new()
	board.size = Vector3(3.6, 2.4, 0.3)
	_add_mesh(sign_node, board, red, Vector3(0.0, 8.6, 0.0))
	var board_face := BoxMesh.new()
	board_face.size = Vector3(3.2, 1.0, 0.32)
	_add_mesh(sign_node, board_face, white, Vector3(0.0, 8.2, 0.0))
	_add_label(sign_node, "FUEL", Vector3(0.0, 9.25, 0.17), 140, 0.01, Color(0.98, 0.95, 0.88))
	_add_label(sign_node, "0.89", Vector3(0.0, 8.2, 0.17), 120, 0.01, Color(0.2, 0.16, 0.14))

	# The canopy is a solid roof the car can drive under, so the pillars under it
	# are solid too.
	for x: float in [-6.5, 6.5]:
		for z: float in [-3.8, 3.8]:
			_add_box_collider(ruin, Vector3(0.6, 4.8, 0.6), Vector3(x, 2.4, z))
	_add_box_collider(ruin, Vector3(24.0, 0.3, 16.0), Vector3(0.0, 0.1, 0.0))
	_add_box_collider(ruin, Vector3(10.0, 3.8, 6.5), Vector3(-13.5, 1.9, 0.0))
	for x: float in [-3.0, 3.0]:
		_add_box_collider(ruin, Vector3(1.4, 1.9, 4.2), Vector3(x, 1.1, 0.0))
	_add_box_collider(ruin, Vector3(0.5, 8.0, 0.5), Vector3(8.0, 4.0, 9.5))


func _build_shed_ruin(points: PackedVector3Array, width: float, t: float) -> void:
	var position := _point_at(points, t)
	var direction := _direction_at(points, t)
	var lateral := Vector3(-direction.z, 0.0, direction.x)
	var yaw := atan2(direction.x, direction.z)

	var ruin := Node3D.new()
	ruin.position = position + lateral * (width * 0.5 + 10.0)
	ruin.position.y = heightfield.get_surface_height(ruin.position.x, ruin.position.z)
	ruin.rotation.y = yaw + 0.18
	add_child(ruin)

	var wall := BoxMesh.new()
	wall.size = Vector3(6.0, 2.8, 0.3)
	for x: float in [-3.0, 3.0]:
		var instance := _add_mesh(ruin, wall, _concrete, Vector3(0.0, 1.4, x))
		instance.rotation.y = PI * 0.5

	var back := BoxMesh.new()
	back.size = Vector3(6.0, 2.6, 0.3)
	_add_mesh(ruin, back, _concrete, Vector3(-2.9, 1.3, 0.0))

	var roof := BoxMesh.new()
	roof.size = Vector3(6.6, 0.25, 6.6)
	var slab := _add_mesh(ruin, roof, _rusty, Vector3(0.6, 3.1, 0.4))
	slab.rotation = Vector3(deg_to_rad(-14.0), 0.0, deg_to_rad(7.0))

	for x: float in [-3.0, 3.0]:
		_add_box_collider(ruin, Vector3(0.3, 2.8, 6.0), Vector3(0.0, 1.4, x))


## The sealed tunnel portal at the end of the highway. Local -Z points into the
## mountain, so everything is built facing back down the road.
func _build_tunnel(points: PackedVector3Array) -> void:
	var last := points[points.size() - 1]
	var direction := _direction_at(points, 1.0)

	var portal := Node3D.new()
	portal.name = "TunnelPortal"
	portal.position = last + direction * 2.0
	portal.basis = Basis.looking_at(direction, Vector3.UP)
	add_child(portal)

	# Facade: two side blocks and a header, leaving an 18 x 9 m opening.
	var side_block := BoxMesh.new()
	side_block.size = Vector3(7.0, 13.0, 4.0)
	for x: float in [-12.5, 12.5]:
		_add_local_box(portal, side_block, _concrete, Vector3(x, 6.5, 0.0))
		_add_box_collider(portal, side_block.size, Vector3(x, 6.5, 0.0))

	var header := BoxMesh.new()
	header.size = Vector3(32.0, 8.0, 4.0)
	_add_local_box(portal, header, _concrete, Vector3(0.0, 13.0, 0.0))
	_add_box_collider(portal, header.size, Vector3(0.0, 13.0, 0.0))

	# Approach retaining walls, stepping down towards the road.
	var wing := BoxMesh.new()
	wing.size = Vector3(1.2, 7.0, 22.0)
	for x: float in [-9.5, 9.5]:
		_add_local_box(portal, wing, _concrete, Vector3(x, 3.5, 12.0))
		_add_box_collider(portal, wing.size, Vector3(x, 3.5, 12.0))

	# The dark throat behind the gates, so no daylight comes through the seams.
	var throat := BoxMesh.new()
	throat.size = Vector3(18.0, 9.0, 1.0)
	_add_local_box(portal, throat, _dark, Vector3(0.0, 4.5, -0.6))

	# Heavy steel gates, chained shut.
	var leaf := BoxMesh.new()
	leaf.size = Vector3(8.9, 8.8, 0.5)
	for x: float in [-4.55, 4.55]:
		var gate := _add_local_box(portal, leaf, _rusty, Vector3(x, 4.4, 0.4))
		for diagonal: float in [-1.0, 1.0]:
			var brace := BoxMesh.new()
			brace.size = Vector3(0.3, 10.4, 0.24)
			var instance := _add_local_box(
				portal, brace, _rusty, Vector3(x, 4.4, 0.72)
			)
			instance.rotation.z = diagonal * deg_to_rad(38.0)

	# Concrete bollards in front of the gates, and the rubble of the last
	# collapse spilling out of the mouth.
	var bollard := BoxMesh.new()
	bollard.size = Vector3(1.8, 1.1, 0.8)
	for index in 5:
		var x := -8.0 + float(index) * 4.0
		_add_local_box(portal, bollard, _concrete, Vector3(x, 0.55, 4.6))

	var rubble := SphereMesh.new()
	rubble.radius = 1.1
	rubble.height = 1.6
	rubble.radial_segments = 6
	rubble.rings = 3
	for index in 14:
		var x := _rng.randf_range(-7.5, 7.5)
		var z := _rng.randf_range(5.2, 9.5)
		var size := _rng.randf_range(0.5, 1.6)
		var instance := _add_local_mesh(portal, rubble, _rock, Vector3(x, size * 0.5, z))
		instance.scale = Vector3(size, size * _rng.randf_range(0.7, 1.2), size)
		instance.rotation = Vector3(_rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU), 0.0)

	# Blocked-road hardware: a striped plank across the approach, and a sign.
	var plank := BoxMesh.new()
	plank.size = Vector3(24.0, 0.3, 0.25)
	_add_local_box(portal, plank, _warning, Vector3(0.0, 1.1, 11.0))

	var sign_post := BoxMesh.new()
	sign_post.size = Vector3(0.14, 2.6, 0.14)
	_add_local_box(portal, sign_post, _rusty, Vector3(-11.0, 1.3, 9.0))

	var sign_panel := BoxMesh.new()
	sign_panel.size = Vector3(4.2, 1.6, 0.12)
	_add_local_box(portal, sign_panel, _warning, Vector3(-8.4, 2.6, 9.0))
	_add_box_collider(portal, sign_panel.size, Vector3(-8.4, 2.6, 9.0))

	# The portal faces back down the road: its local -Z points into the mountain,
	# so the concrete faces the driver at local +Z. A Label3D is read from its own
	# +Z, so the text goes a couple of centimetres proud of those faces with no
	# rotation and no mirroring.
	_add_label(portal, "TUNNEL CLOSED", Vector3(-8.4, 2.72, 9.09), 52, 0.008, Color(0.1, 0.08, 0.06))
	_add_label(portal, "CINDER PASS TUNNEL", Vector3(0.0, 12.2, 2.06), 96, 0.012, Color(0.88, 0.86, 0.8))
	_add_label(portal, "ROUTE 9   EAST", Vector3(0.0, 10.6, 2.06), 56, 0.009, Color(0.76, 0.72, 0.64))

	# Two work lamps still hanging under the header.
	var lamp := BoxMesh.new()
	lamp.size = Vector3(0.9, 0.2, 0.35)
	var lamp_material := StandardMaterial3D.new()
	lamp_material.albedo_color = Color(1.0, 0.85, 0.6)
	lamp_material.emission_enabled = true
	lamp_material.emission = Color(1.0, 0.8, 0.5)
	lamp_material.emission_energy_multiplier = 2.0
	for x: float in [-6.5, 6.5]:
		_add_local_box(portal, lamp, lamp_material, Vector3(x, 8.4, 2.2))

	# Colliders for the facade, the gates and the bollards.
	var gate_block := StaticBody3D.new()
	var gate_shape := CollisionShape3D.new()
	var gate_box := BoxShape3D.new()
	gate_box.size = Vector3(18.0, 9.0, 1.2)
	gate_shape.shape = gate_box
	gate_shape.position = Vector3(0.0, 4.5, 0.4)
	gate_block.add_child(gate_shape)

	var bollard_block := StaticBody3D.new()
	var bollard_shape := CollisionShape3D.new()
	var bollard_box := BoxShape3D.new()
	bollard_box.size = Vector3(20.0, 1.1, 0.9)
	bollard_shape.shape = bollard_box
	bollard_shape.position = Vector3(0.0, 0.55, 4.6)
	bollard_block.add_child(bollard_shape)

	portal.add_child(gate_block)
	portal.add_child(bollard_block)


## The western end of the highway: the paving stops at the cliff, the barrier is
## torn open and a crooked sign warns about the drop.
func _build_cliff_end(points: PackedVector3Array, width: float) -> void:
	var first := points[0]
	var direction := -_direction_at(points, 0.0)

	var node := Node3D.new()
	node.name = "CliffEnd"
	node.position = first
	node.rotation = Vector3(0.0, atan2(direction.x, direction.z), 0.0)
	add_child(node)

	var barrier := BoxMesh.new()
	barrier.size = Vector3(3.4, 1.0, 0.8)
	var yaw_step := 0.35
	for index in 4:
		var x := -5.1 + float(index) * 3.4
		var instance := _add_local_box(node, barrier, _concrete, Vector3(x, 0.5, -3.0))
		instance.rotation.y = yaw_step * float(index) - 0.5

	var plank := BoxMesh.new()
	plank.size = Vector3(16.0, 0.25, 0.22)
	var plank_instance := _add_local_box(node, plank, _warning, Vector3(0.0, 1.15, -5.0))
	plank_instance.rotation.y = deg_to_rad(6.0)

	var post := BoxMesh.new()
	post.size = Vector3(0.14, 2.4, 0.14)
	_add_local_box(node, post, _rusty, Vector3(-7.0, 1.2, -6.0))

	var sign_panel := BoxMesh.new()
	sign_panel.size = Vector3(4.4, 1.7, 0.12)
	_add_local_box(node, sign_panel, _warning, Vector3(-4.4, 2.4, -6.0))

	# This node's local +Z points off the cliff, away from the road, so the panel
	# is mounted on its -Z side: the driver arrives from -Z and the readable face
	# is the one turned back towards them. The labels are turned a half turn to
	# match, which rotates the text plane rather than mirroring it.
	_add_label(node, "END OF ROUTE 9", Vector3(-4.4, 2.55, -6.09), 54, 0.008, Color(0.12, 0.09, 0.06), PI)
	_add_label(node, "CLIFF AHEAD", Vector3(-4.4, 2.2, -6.09), 40, 0.008, Color(0.45, 0.16, 0.1), PI)

	var rubble := SphereMesh.new()
	rubble.radius = 1.0
	rubble.height = 1.4
	rubble.radial_segments = 6
	rubble.rings = 3
	for index in 9:
		var size := _rng.randf_range(0.4, 1.3)
		var instance := _add_local_mesh(
			node,
			rubble,
			_rock,
			Vector3(_rng.randf_range(-8.0, 8.0), size * 0.5, _rng.randf_range(-1.5, 2.5))
		)
		instance.scale = Vector3(size, size, size)
		instance.rotation = Vector3(_rng.randf_range(0.0, TAU), 0.0, 0.0)


func _point_at(points: PackedVector3Array, t: float) -> Vector3:
	if points.is_empty():
		return Vector3.ZERO
	var index := clampi(int(round(t * float(points.size() - 1))), 0, points.size() - 1)

	return points[index]


func _direction_at(points: PackedVector3Array, t: float) -> Vector3:
	if points.size() < 2:
		return Vector3.FORWARD
	var index := clampi(int(round(t * float(points.size() - 1))), 0, points.size() - 1)
	var a := points[maxi(index - 1, 0)]
	var b := points[mini(index + 1, points.size() - 1)]
	var direction := b - a
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return Vector3.FORWARD

	return direction.normalized()


func _add_multimesh(
	node_name: String,
	mesh: Mesh,
	material: Material,
	transforms: Array[Transform3D]
) -> void:
	if transforms.is_empty():
		return

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for index in transforms.size():
		multimesh.set_instance_transform(index, transforms[index])

	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.material_override = material
	add_child(instance)


func _add_mesh(
	parent: Node3D,
	mesh: Mesh,
	material: Material,
	position: Vector3
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)

	return instance


func _add_local_box(
	parent: Node3D,
	mesh: Mesh,
	material: Material,
	position: Vector3
) -> MeshInstance3D:
	return _add_mesh(parent, mesh, material, position)


func _add_local_mesh(
	parent: Node3D,
	mesh: Mesh,
	material: Material,
	position: Vector3
) -> MeshInstance3D:
	return _add_mesh(parent, mesh, material, position)


func _add_box_collider(parent: Node3D, size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	parent.add_child(body)


## A flat sign face, read from the parent's local +Z.
##
## `double_sided = false` is the fix for the mirrored text: a Label3D left
## double-sided draws its text again on the back face, mirrored, which is what a
## player saw after walking round a sign. A painted sign has one readable side.
func _add_label(
	parent: Node3D,
	text: String,
	position: Vector3,
	font_size: int,
	pixel_size: float,
	color: Color,
	yaw: float = 0.0
) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.modulate = color
	label.shaded = false
	label.double_sided = false
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = position
	label.rotation.y = yaw
	parent.add_child(label)
