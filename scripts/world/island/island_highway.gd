class_name IslandHighway
extends Node3D
## Dresses the abandoned highway and its paved spurs: the broken lane markings, the
## cracks, the damaged guardrails and the debris.
##
## The road surface itself belongs to `IslandRoads`, its bench to
## `IslandHeightfield`, and the ruins beside it to `IslandPois`.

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
## Distance at which the paint is no longer drawn, in metres.
var marking_range: float = 700.0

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
## Cracks per kilometre of asphalt.
var crack_density: float = 23.0

@export_group("Look")
var marking_color: Color = Color(0.96, 0.94, 0.86)
var rail_color: Color = Color(0.8, 0.76, 0.68)
var concrete_color: Color = Color(0.84, 0.79, 0.7)
var dark_color: Color = Color(0.05, 0.05, 0.07)
var rock_color: Color = Color(0.7, 0.46, 0.36)

var _rng := RandomNumberGenerator.new()
var _road: Dictionary = {}
## The asphalt to paint, from `IslandRoads.paved_runs`.
var paved_runs: Array[Dictionary] = []
var prop_exclusions: Array[Vector3] = []

var _marking: Material
var _dark: Material
var _rail: Material
var _concrete: Material
var _rock: Material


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

	_build_guardrails(points, width)
	_build_debris(points, width)

	# Paint has its own generator: the rails and debris, which have collision,
	# stay where they are when the markings change.
	_rng.seed = world_seed + 1
	for run: Dictionary in paved_runs:
		_build_centre_line(run["points"])
		_build_edge_lines(run["points"], run["width"])
		_build_cracks(run["points"], run["width"])


func _init_materials() -> void:
	_marking = _make_material(marking_color, 0.85)
	_dark = _make_material(dark_color, 1.0)
	_rail = _make_material(rail_color, 0.6, true)
	_concrete = _make_material(concrete_color, 0.95)
	_rock = _make_material(rock_color, 0.98)


## A toon-shaded prop material (see `IslandMaterials.prop`).
func _make_material(color: Color, roughness: float, metallic: bool = false) -> Material:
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
	_add_multimesh("Markings%d" % int(offset * 10.0), mesh, material, transforms, marking_range)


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
		if absf(mid.x - 3000) < 20 and absf(mid.z) > 101 and absf(mid.z) < 101 + rail_tunnel_approach:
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

	var length := road_length(points)
	for index in roundi(length * 0.001 * crack_density):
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

	_add_multimesh("Cracks", mesh, _dark, transforms, marking_range)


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
		var offset := _rng.randf_range(width * 0.59, width * 0.74) * side
		position += lateral * offset
		if heightfield.is_in_camp(position.x, position.z):
			continue
		position.y = heightfield.get_surface_height(position.x, position.z) + 0.2
		prop_exclusions.append(Vector3(position.x, position.z, 1.5))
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


func road_length(points: PackedVector3Array) -> float:
	var total := 0.0
	for index in points.size() - 1:
		total += points[index].distance_to(points[index + 1])
	return total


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
	transforms: Array[Transform3D],
	view_range: float = 1180.0
) -> void:
	if transforms.is_empty():
		return

	var cells := {}
	for pose in transforms:
		var key := Vector2i(floori(pose.origin.x / 400), floori(pose.origin.z / 400))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(pose)
	for key: Vector2i in cells:
		_emit_cell(node_name, mesh, material, cells[key], Vector3(key.x * 400 + 200, 0, key.y * 400 + 200), view_range)


func _emit_cell(node_name: String, mesh: Mesh, material: Material, transforms: Array, center: Vector3, view_range: float) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for index in transforms.size():
		multimesh.set_instance_transform(index, transforms[index].translated(-center))

	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.position = center
	instance.visibility_range_end = view_range
	instance.multimesh = multimesh
	instance.material_override = material
	add_child(instance)
