class_name IslandDetails
extends Node3D
## Small road details: tyre marks on the highway, dust patches on the gravel and
## dirt roads, sand drifts creeping in from the edges of the highway and the
## gravel roads, and white reflector posts along both edges of the gravel and
## dirt roads.
##
## The marks are `Decal` nodes. They project only onto the render layer
## `DECAL_LAYER`, which the terrain and the road ribbons carry, so a car driving
## through a decal's box is never painted. They fade out with distance. The
## posts are a `MultiMesh` per 250 m cell, drawn only nearby, without collision.
## Nothing here touches physics. Textures are generated once in code.

## Render layer 20: what the road decals may project onto.
const DECAL_LAYER := 1 << 19

var heightfield: IslandHeightfield
var road_index: IslandRoadIndex

@export var detail_seed: int = 5150
@export var tyre_mark_count: int = 70
@export var dust_patch_count: int = 90
@export var decal_fade_begin: float = 110.0
@export var decal_fade_length: float = 50.0
## Distance between two reflector posts along a road, in metres.
@export var post_spacing: float = 45.0
@export var post_distance: float = 320.0
@export var cell_size: float = 250.0
## Roughly one sand drift every this many metres per road edge, more in the
## dune sea and the open desert.
@export var drift_spacing: float = 70.0

var _rng := RandomNumberGenerator.new()
var _tyre_texture: Texture2D
var _dust_texture: Texture2D
var _drift_texture: Texture2D


func build(field: IslandHeightfield, roads: IslandRoadIndex) -> void:
	heightfield = field
	road_index = roads
	_rng.seed = detail_seed
	_tyre_texture = _make_tyre_texture()
	_dust_texture = _make_dust_texture()

	var marks := Node3D.new()
	marks.name = "RoadMarks"
	add_child(marks)

	for road_number in field.roads.size():
		var road: Dictionary = field.roads[road_number]
		var surface: int = road["surface"]
		if surface == IslandHeightfield.Surface.PAVED:
			_scatter_decals(marks, road, tyre_mark_count, true)
		elif surface != IslandHeightfield.Surface.OFFROAD:
			_scatter_decals(marks, road, int(dust_patch_count / 6.0), false)

	_build_posts()
	_build_sand_drifts(marks)


## Tongues of wind-blown sand lying over the edges of the highway and the
## gravel roads: decals, so they are paint on the surface and never a bump
## under the wheels. Their own random generator keeps the other details put.
func _build_sand_drifts(parent: Node3D) -> void:
	_drift_texture = _make_drift_texture()
	var rng := RandomNumberGenerator.new()
	rng.seed = detail_seed + 77
	var placed := 0
	for road: Dictionary in heightfield.roads:
		var surface: int = road["surface"]
		if surface != IslandHeightfield.Surface.PAVED and surface != IslandHeightfield.Surface.GRAVEL:
			continue
		var points: PackedVector3Array = road["points"]
		var half := float(road["width"]) * 0.5
		var travelled := 0.0
		for index in range(points.size() - 1):
			var a := points[index]
			var b := points[index + 1]
			var flat := Vector2(b.x - a.x, b.z - a.z)
			var length := flat.length()
			if length < 0.05:
				continue
			travelled += length
			if travelled < drift_spacing * 0.5:
				continue
			var w := heightfield.zones.weights(b.x, b.z) if heightfield.zones != null else Vector4(1, 0, 0, 0)
			var sandy := 0.35 + 0.65 * clampf(w.x + w.w, 0.0, 1.0)
			if rng.randf() > sandy * travelled / drift_spacing:
				continue
			travelled = 0.0

			var forward := Vector3(flat.x, 0.0, flat.y) / length
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var outward := Vector3(-forward.z, 0.0, forward.x) * side
			var across := rng.randf_range(3.0, 5.5)
			var spot := a.lerp(b, rng.randf()) + outward * (half - across * rng.randf_range(0.2, 0.35))
			spot.y = heightfield.get_surface_height(spot.x, spot.z)

			var decal := Decal.new()
			decal.name = "SandDrift"
			decal.cull_mask = DECAL_LAYER
			decal.texture_albedo = _drift_texture
			decal.size = Vector3(across, 2.0, rng.randf_range(6.0, 16.0))
			decal.modulate = Color(1, 1, 1, rng.randf_range(0.7, 0.95))
			decal.distance_fade_enabled = true
			decal.distance_fade_begin = decal_fade_begin
			decal.distance_fade_length = decal_fade_length
			decal.upper_fade = 0.2
			decal.lower_fade = 0.2
			decal.normal_fade = 0.4
			parent.add_child(decal)
			decal.global_position = spot
			# Local +X (the texture's u) points away from the road, so the
			# heavy end of the drift lies off the road and its tongue reaches in.
			var x_axis := outward.rotated(Vector3.UP, rng.randf_range(-0.15, 0.15))
			decal.global_basis = Basis(x_axis, Vector3.UP, x_axis.cross(Vector3.UP))
			placed += 1
	print("[IslandDetails] %d sand drifts" % placed)


## Places `count` decals at random points along one road.
func _scatter_decals(parent: Node3D, road: Dictionary, count: int, tyre: bool) -> void:
	var points: PackedVector3Array = road["points"]
	var width: float = road["width"]
	if points.size() < 4:
		return

	for index in count:
		var at := _rng.randi_range(1, points.size() - 3)
		var a := points[at]
		var b := points[at + 1]
		var t := _rng.randf()
		var spot := a.lerp(b, t)
		var forward := b - a
		forward.y = 0.0
		if forward.length_squared() < 0.0001:
			continue
		forward = forward.normalized()
		var side := Vector3(-forward.z, 0.0, forward.x)

		var decal := Decal.new()
		decal.cull_mask = DECAL_LAYER
		decal.distance_fade_enabled = true
		decal.distance_fade_begin = decal_fade_begin
		decal.distance_fade_length = decal_fade_length
		decal.upper_fade = 0.2
		decal.lower_fade = 0.2
		decal.normal_fade = 0.4

		if tyre:
			# Marks run with the traffic, inside a lane, with a slight skew.
			var lane := (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(1.5, width * 0.5 - 2.6)
			spot += side * lane
			decal.texture_albedo = _tyre_texture
			decal.size = Vector3(1.9, 2.0, _rng.randf_range(9.0, 22.0))
			decal.albedo_mix = 1.0
			decal.modulate = Color(1, 1, 1, _rng.randf_range(0.45, 0.8))
			forward = forward.rotated(Vector3.UP, _rng.randf_range(-0.05, 0.05))
		else:
			spot += side * _rng.randf_range(-width * 0.3, width * 0.3)
			decal.texture_albedo = _dust_texture
			var size := _rng.randf_range(width * 0.9, width * 1.8)
			decal.size = Vector3(size, 2.0, size * _rng.randf_range(1.2, 2.2))
			decal.modulate = Color(1, 1, 1, _rng.randf_range(0.5, 0.85))
			forward = forward.rotated(Vector3.UP, _rng.randf_range(-0.4, 0.4))

		spot.y = heightfield.get_surface_height(spot.x, spot.z)
		decal.name = "TyreMark" if tyre else "Dust"
		parent.add_child(decal)
		decal.global_position = spot
		# A decal projects along its local -Y, and its texture's length runs
		# along local Z: down onto the road, lengthwise along it.
		decal.global_basis = Basis(side, Vector3.UP, -forward)


## White posts with a black band and an orange reflector, on both edges of the
## gravel and dirt roads, skipping any spot that would stand on another road.
func _build_posts() -> void:
	var transforms: Array[Transform3D] = []
	for road_number in heightfield.roads.size():
		var road: Dictionary = heightfield.roads[road_number]
		var surface: int = road["surface"]
		if surface != IslandHeightfield.Surface.GRAVEL and surface != IslandHeightfield.Surface.DIRT:
			continue
		var points: PackedVector3Array = road["points"]
		var offset := float(road["width"]) * 0.5 + 1.1
		var travelled := 0.0
		var next_post := post_spacing * 0.5
		for index in range(points.size() - 1):
			var a := points[index]
			var b := points[index + 1]
			var flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
			var length := flat.length()
			if length < 0.01:
				continue
			var forward := flat / length
			var side := Vector3(-forward.z, 0.0, forward.x)
			while next_post <= travelled + length:
				var along := a.lerp(b, (next_post - travelled) / length)
				for side_sign: float in [-1.0, 1.0]:
					var spot := along + side * offset * side_sign
					# Clear of every road surface, including this one's bends.
					if road_index.clearance(spot.x, spot.z) < 0.6:
						continue
					if heightfield.is_in_camp(spot.x, spot.z):
						continue
					spot.y = heightfield.get_height(spot.x, spot.z) - 0.1
					var yaw := atan2(forward.x, forward.z) + _rng.randf_range(-0.12, 0.12)
					var tilt := Basis(Vector3.UP, yaw).rotated(side, _rng.randf_range(-0.05, 0.05))
					transforms.append(Transform3D(tilt, spot))
				next_post += post_spacing
			travelled += length

	_emit_cells("ReflectorPosts", _make_post_mesh(), transforms)


func _emit_cells(node_name: String, mesh: Mesh, transforms: Array[Transform3D]) -> void:
	if transforms.is_empty():
		return
	var layer := Node3D.new()
	layer.name = node_name
	add_child(layer)

	var cells: Dictionary = {}
	for xform in transforms:
		var key := Vector2i(int(floor(xform.origin.x / cell_size)), int(floor(xform.origin.z / cell_size)))
		if not cells.has(key):
			cells[key] = []
		(cells[key] as Array).append(xform)

	var material := IslandMaterials.load_or(
		"res://resources/materials/vegetation_toon.tres", IslandMaterials.prop(Color.WHITE, 0.8)
	)
	for key: Vector2i in cells:
		var members: Array = cells[key]
		var center := Vector3((float(key.x) + 0.5) * cell_size, 0.0, (float(key.y) + 0.5) * cell_size)
		center.y = heightfield.get_height(center.x, center.z)
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = mesh
		multimesh.instance_count = members.size()
		for slot in members.size():
			var xform: Transform3D = members[slot]
			xform.origin -= center
			multimesh.set_instance_transform(slot, xform)
		var instance := MultiMeshInstance3D.new()
		instance.name = "%s_%d_%d" % [node_name, key.x, key.y]
		instance.multimesh = multimesh
		instance.material_override = material
		instance.position = center
		instance.visibility_range_end = post_distance + cell_size * 0.7072
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.add_child(instance)


func _make_post_mesh() -> Mesh:
	var st := IslandMeshes.begin()
	var white := Color(0.97, 0.96, 0.92)
	var black := Color(0.1, 0.1, 0.12)
	var orange := Color(1.0, 0.55, 0.15)
	IslandMeshes.add_box(st, Vector3(0, 0.45, 0), Vector3(0.12, 1.0, 0.12), white)
	IslandMeshes.add_box(st, Vector3(0, 1.02, 0), Vector3(0.125, 0.16, 0.125), black)
	IslandMeshes.add_box(st, Vector3(0, 1.02, 0), Vector3(0.13, 0.08, 0.04), orange)
	IslandMeshes.add_box(st, Vector3(0, 1.14, 0), Vector3(0.12, 0.08, 0.12), white)
	return st.commit()


## Two parallel rubber stripes with ragged alpha, fading out at both ends.
func _make_tyre_texture() -> Texture2D:
	var width := 64
	var height := 256
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = detail_seed
	noise.frequency = 0.08
	for y in height:
		var v := float(y) / float(height - 1)
		var ends := sin(PI * v)
		for x in width:
			var u := float(x) / float(width - 1)
			var stripe := maxf(
				1.0 - smoothstep(0.05, 0.11, absf(u - 0.22)),
				1.0 - smoothstep(0.05, 0.11, absf(u - 0.78))
			)
			var ragged := 0.6 + 0.4 * noise.get_noise_2d(float(x) * 3.0, float(y))
			var alpha := clampf(stripe * ends * ragged, 0.0, 1.0)
			image.set_pixel(x, y, Color(0.06, 0.055, 0.06, alpha))

	return ImageTexture.create_from_image(image)


## A sand drift: solid sand along the outer edge (u = 1) reaching inward in
## wavy, rippled tongues that thin out towards u = 0 and at both ends.
func _make_drift_texture() -> Texture2D:
	var width := 64
	var height := 256
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = detail_seed + 3
	noise.frequency = 0.03
	noise.fractal_octaves = 3
	for y in height:
		var v := float(y) / float(height - 1)
		var ends := smoothstep(0.0, 0.25, v) * smoothstep(1.0, 0.75, v)
		var reach := 0.25 + 0.3 * (0.5 + 0.5 * noise.get_noise_1d(float(y) * 1.5)) + (1.0 - ends) * 0.5
		for x in width:
			var u := float(x) / float(width - 1)
			var body := smoothstep(reach - 0.12, reach + 0.12, u)
			var ripple := 0.85 + 0.15 * sin(float(y) * 0.9 + noise.get_noise_2d(float(x) * 2.0, float(y)) * 4.0)
			var alpha := clampf(body * ends * ripple, 0.0, 1.0)
			image.set_pixel(x, y, Color(0.9, 0.76, 0.56, alpha))

	return ImageTexture.create_from_image(image)


## A soft round patch of pale dust with a noisy edge.
func _make_dust_texture() -> Texture2D:
	var size := 128
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = detail_seed + 1
	noise.frequency = 0.05
	noise.fractal_octaves = 3
	for y in size:
		for x in size:
			var p := Vector2(float(x), float(y)) / float(size - 1) * 2.0 - Vector2.ONE
			var n := noise.get_noise_2d(float(x), float(y))
			var radial := 1.0 - smoothstep(0.35 + n * 0.25, 0.95, p.length())
			var alpha := clampf(radial * (0.7 + 0.3 * n), 0.0, 1.0)
			image.set_pixel(x, y, Color(0.86, 0.76, 0.6, alpha))

	return ImageTexture.create_from_image(image)
