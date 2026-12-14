class_name IslandProps
extends Node3D
## The desert's man-made leftovers and dead things:
## - a power line of wooden poles with sagging wires along the highway,
## - rusted car wrecks, upright, on their side or on the roof, as cover,
## - bleached cattle skulls and bones,
## - runs of old wooden ranch fence beside the gravel and dirt roads,
## - oil drums around the wrecks and the points of interest,
## - two oil pumpjacks that keep nodding, each with a rusty storage tank.
##
## Wrecks can intrude into one side of a road. Camps stay clear. Wrecks, drums, poles, pumpjacks and
## tanks have collision; skulls, bones, fences and wires are drawn only, so a
## car can drive through a rotten fence. Small things are drawn as MultiMesh in
## square cells with a visibility range, like the scatter.

var heightfield: IslandHeightfield
var road_index: IslandRoadIndex
## Footprints already taken (landmarks), as `Vector3(x, z, radius)`. The props
## keep clear of them and add the pumpjack sites to them.
var exclusions: Array[Vector3] = []
## Footprints of the props themselves, for the scatter to keep plants out of.
var footprints: Array[Vector3] = []

@export var props_seed: int = 5150
@export var cell_size: float = 250.0
@export var pole_spacing: float = 48.0
@export var pole_offset: float = 11.0
@export var wire_sag: float = 1.3
@export var wreck_count: int = 34
var wreck_variations: Array[PackedScene] = []
var wreck_weights := Vector3(75, 23, 2)
var wreck_exclusions: Array[Vector3] = []
@export var fuel_cache_count: int = 48
@export var skull_count: int = 220
@export var bone_count: int = 300
@export var fence_chance: float = 0.012

var _rng := RandomNumberGenerator.new()
var _material: Material
var _wire_material: Material
var _barrels: Array[Transform3D] = []
var _barrel_colors: Array[Color] = []


func build(field: IslandHeightfield, roads: IslandRoadIndex) -> void:
	heightfield = field
	road_index = roads
	_rng.seed = props_seed
	_material = IslandMaterials.load_or(
		"res://resources/materials/vegetation_toon.tres", IslandMaterials.prop(Color.WHITE, 0.8)
	)
	_wire_material = IslandMaterials.prop(Color(0.16, 0.15, 0.15), 0.9)

	_build_power_line()
	_build_pumpjacks()
	_build_fuel_caches()
	_dress_water_tower()
	_build_wrecks()
	_build_bones()
	_build_fences()
	_build_barrels()


# --- power line ---------------------------------------------------------------


func _build_power_line() -> void:
	var highway: Dictionary = {}
	for road: Dictionary in heightfield.roads:
		if int(road["surface"]) == IslandHeightfield.Surface.PAVED:
			highway = road
			break
	if highway.is_empty():
		return

	var points: PackedVector3Array = highway["points"]
	var offset := float(highway["width"]) * 0.5 + pole_offset
	var poles: Array[Transform3D] = []
	var travelled := pole_spacing
	var spans := IslandMeshes.begin()
	var span_count := 0
	var previous := Transform3D()
	var has_previous := false
	var group_origin := Vector3.ZERO
	var group := 0

	for index in range(points.size() - 1):
		var a := points[index]
		var b := points[index + 1]
		var flat := Vector2(b.x - a.x, b.z - a.z)
		var length := flat.length()
		if length < 0.05:
			continue
		travelled += length
		if travelled < pole_spacing:
			continue
		travelled = 0.0

		var direction := Vector3(flat.x, 0.0, flat.y) / length
		var lateral := Vector3(-direction.z, 0.0, direction.x)
		var spot := b + lateral * offset
		if not _free(spot.x, spot.z, 1.5):
			has_previous = false
			continue
		spot.y = heightfield.get_surface_height(spot.x, spot.z)
		var basis := Basis(Vector3.UP, atan2(direction.x, direction.z))
		var lean := _rng.randf_range(-0.05, 0.05)
		if _rng.randf() < 0.1:
			lean = _rng.randf_range(-0.14, 0.14)
		basis = basis * Basis(Vector3.RIGHT, lean)
		var pole := Transform3D(basis, spot)
		poles.append(pole)
		footprints.append(Vector3(spot.x, spot.z, 1.2))

		if has_previous and previous.origin.distance_to(pole.origin) < pole_spacing * 2.2:
			if span_count == 0:
				group_origin = previous.origin
			for x in IslandMeshes.POLE_WIRE_X:
				var attach := Vector3(x, IslandMeshes.POLE_WIRE_HEIGHT if x != 0.0 else 9.48, 0.0)
				_add_wire(spans, previous * attach - group_origin, pole * attach - group_origin)
			span_count += 1
			if span_count >= 12:
				_commit_wires(spans, group_origin, group)
				group += 1
				spans = IslandMeshes.begin()
				span_count = 0
				group_origin = pole.origin
		previous = pole
		has_previous = true

	if span_count > 0:
		_commit_wires(spans, group_origin, group)

	var colors: Array[Color] = []
	for pole in poles:
		colors.append(Color(1, 1, 1) * _rng.randf_range(0.85, 1.05))
	var pole_mesh := IslandMeshes.power_pole()
	_emit_cells("PowerPoles", pole_mesh, poles, colors, 1100.0, true)
	var collider := BoxMesh.new()
	collider.size = Vector3(0.3, 9.6, 0.3)
	var shifted: Array[Transform3D] = []
	for pole in poles:
		shifted.append(pole * Transform3D(Basis.IDENTITY, Vector3(0.0, 4.3, 0.0)))
	IslandCollision.add_trimesh(self, "PowerPoleCollision", IslandCollision.instance_triangles(collider, shifted))
	print("[IslandProps] %d power poles" % poles.size())


## One sagging wire between two insulators, as a thin chain of prisms.
func _add_wire(st: SurfaceTool, from: Vector3, to: Vector3) -> void:
	var steps := 10
	var dark := Color(0.16, 0.15, 0.15)
	var last := from
	for step in range(1, steps + 1):
		var t := float(step) / float(steps)
		var point := from.lerp(to, t)
		point.y -= wire_sag * 4.0 * t * (1.0 - t)
		IslandMeshes.add_prism(st, last, point, 0.025, 0.025, 3, dark, dark)
		last = point


func _commit_wires(st: SurfaceTool, origin: Vector3, group: int) -> void:
	var instance := MeshInstance3D.new()
	instance.name = "Wires_%d" % group
	instance.mesh = st.commit()
	instance.material_override = _wire_material
	instance.position = origin
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = 700.0
	add_child(instance)


# --- wrecks ---------------------------------------------------------------------


func _build_wrecks() -> void:
	if wreck_variations.is_empty() or wreck_weights.is_zero_approx():
		return
	var placed := Vector3i.ZERO
	var counts := Vector3i.ZERO
	var goal: Vector3 = wreck_weights * (float(wreck_count) / (wreck_weights.x + wreck_weights.y + wreck_weights.z))
	for index in wreck_count:
		var outstanding: Vector3 = goal - Vector3(counts)
		counts[outstanding.max_axis_index()] += 1
	var spots: Array[Vector2] = []
	var drum_sites: Array[Vector2] = []
	for kind: int in 3:
		var roads: Array[int] = []
		for index in heightfield.roads.size():
			var surface: int = heightfield.roads[index]["surface"]
			if (kind == 0 and surface == IslandHeightfield.Surface.PAVED) or (
				kind == 1 and surface in [IslandHeightfield.Surface.GRAVEL, IslandHeightfield.Surface.DIRT]
			):
				roads.append(index)
		for attempt in counts[kind] * 80:
			if placed[kind] >= counts[kind]:
				break
			var sample: Vector4 = _wreck_spot(kind, roads)
			var at := Vector2(sample.x, sample.y)
			if not at.is_finite() or not _wreck_clear(at, spots):
				continue
			var normal: Vector3 = heightfield.get_normal(at.x, at.y)
			if normal.y < 0.93:
				continue
			var scene: PackedScene = wreck_variations[_rng.randi_range(0, wreck_variations.size() - 1)]
			if scene == null:
				continue
			var node: Node = scene.instantiate()
			var wreck := node as AbandonedWreck
			if wreck == null:
				node.free()
				continue
			var heading := Vector3(sin(sample.z), 0.0, cos(sample.z)).slide(normal).normalized()
			var basis := Basis(normal.cross(heading), normal, heading)
			var roll: float = _rng.randf_range(-0.15, 0.15)
			if not bool(sample.w) and _rng.randf() < 0.18:
				roll += _rng.randf_range(0.55, 1.7) * (-1.0 if _rng.randf() < 0.5 else 1.0)
			basis *= Basis(Vector3.BACK, roll)
			wreck.configure(_rng.randi_range(0, 2), _rng.randi_range(0, 5), _rng.randf_range(0, 30))
			var burial: float = _rng.randf_range(0.20, 0.53) if not bool(sample.w) and _rng.randf() < 0.29 else 0.04
			wreck.transform = Transform3D(basis, Vector3(at.x, wreck.ground_offset(heightfield, at, basis) - burial, at.y))
			wreck.set_meta(&"wreck_region", kind)
			add_child(wreck)
			wreck.add_to_group(AbandonedWreck.GROUP, true)
			spots.append(at)
			footprints.append(Vector3(at.x, at.y, 3.0))
			placed[kind] += 1
			if not bool(sample.w):
				drum_sites.append(at + Vector2(cos(sample.z), -sin(sample.z)) * 5.3)
	for site: Vector2 in drum_sites:
		if _rng.randf() < 0.7:
			_barrel_cluster(site, _rng.randi_range(1, 3))
	print("[IslandProps] %s wrecks (paved / dirt and gravel / sand)" % placed)


## X/Z position, yaw and whether the shell occupies part of the driving surface.
func _wreck_spot(kind: int, roads: Array[int]) -> Vector4:
	if kind == 2:
		var x: float = _rng.randf_range(-heightfield.width * 0.46, heightfield.width * 0.46)
		var z: float = _rng.randf_range(-heightfield.depth * 0.46, heightfield.depth * 0.46)
		if road_index.clearance(x, z) < 55.0:
			return Vector4(INF, INF, 0, 0)
		return Vector4(x, z, _rng.randf_range(0, TAU), 0)
	if roads.is_empty():
		return Vector4(INF, INF, 0, 0)
	var index: int = roads[_rng.randi_range(0, roads.size() - 1)]
	var road: Dictionary = heightfield.roads[index]
	var points: PackedVector3Array = road["points"]
	if points.size() < 4:
		return Vector4(INF, INF, 0, 0)
	var segment: int = _rng.randi_range(1, points.size() - 3)
	var a: Vector3 = points[segment]
	var b: Vector3 = points[segment + 1]
	var direction := Vector2(b.x - a.x, b.z - a.z).normalized()
	if direction.is_zero_approx():
		return Vector4(INF, INF, 0, 0)
	var half_width: float = float(road["width"]) * 0.5
	var yaw_delta: float = _rng.randf_range(-0.35, 0.35)
	var on_road: bool = _rng.randf() < 0.27
	var lateral_reach: float = 1.08 * absf(cos(yaw_delta)) + 2.5 * absf(sin(yaw_delta))
	# Keep a clear passing corridor even on a single-track dirt road.
	var on_offset: float = maxf(half_width - 0.23, 3.25 + lateral_reach - half_width)
	var lateral: float = on_offset if on_road else half_width + _rng.randf_range(4.5, 13.0)
	if on_road and lateral + lateral_reach > half_width + 0.26 and kind == 0:
		# The paved route has a guardrail close to the edge.
		lateral = half_width - lateral_reach - 0.22
	on_road = on_road and lateral > 0 and lateral - lateral_reach < half_width
	if not on_road:
		lateral = half_width + _rng.randf_range(4.5, 13.0)
		if _rng.randf() < 0.25:
			yaw_delta += _rng.randf_range(-1.3, 1.3)
	var center := Vector2(a.x, a.z).lerp(Vector2(b.x, b.z), _rng.randf())
	var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
	var at: Vector2 = center + Vector2(-direction.y, direction.x) * side * lateral
	if road_index.clearance(at.x, at.y, index) < 5.0:
		return Vector4(INF, INF, 0, 0)
	return Vector4(at.x, at.y, atan2(direction.x, direction.y) + yaw_delta
		+ (PI if _rng.randf() < 0.5 else 0.0), 1.0 if on_road else 0.0)


func _wreck_clear(at: Vector2, spots: Array[Vector2]) -> bool:
	if heightfield.basin_distance(at.x, at.y) < 30.0 or heightfield.is_in_camp(at.x, at.y):
		return false
	for spot: Vector2 in spots:
		if at.distance_squared_to(spot) < 78.0 * 78.0:
			return false
	for zones: Array[Vector3] in [exclusions, footprints, wreck_exclusions]:
		for zone: Vector3 in zones:
			if at.distance_squared_to(Vector2(zone.x, zone.y)) < (zone.z + 3.0) ** 2:
				return false
	return true


# --- points of interest ---------------------------------------------------------


## Two pumpjacks beside the gravel roads, each with a storage tank and drums.
func _build_pumpjacks() -> void:
	var built := 0
	for road: Dictionary in heightfield.roads:
		if built >= 2:
			break

		if int(road["surface"]) != IslandHeightfield.Surface.GRAVEL:
			continue
		var points: PackedVector3Array = road["points"]
		for t: float in [0.35, 0.55, 0.75, 0.25, 0.85]:
			var index := clampi(int(t * float(points.size() - 1)), 0, points.size() - 2)
			var a := points[index]
			var b := points[index + 1]
			var flat := Vector2(b.x - a.x, b.z - a.z).normalized()
			var lateral := Vector2(-flat.y, flat.x)
			var site := Vector2(a.x, a.z) + lateral * (float(road["width"]) * 0.5 + 32.0)
			if not _site_ok(site, 12.0):
				site = Vector2(a.x, a.z) - lateral * (float(road["width"]) * 0.5 + 32.0)
				if not _site_ok(site, 12.0):
					continue
			_place_pumpjack(site, atan2(flat.x, flat.y) + PI * 0.5, built)
			built += 1
			break


## Scatters small, partly filled rusted tanks where the player can reach them.
func _build_fuel_caches() -> void:
	var models: Array[PackedScene] = [
		preload("res://Models/Gas_Tank_Rust1/Gas_tank_rust1.gltf"),
		preload("res://Models/Gas_Tank_Rust2/Gas_tank_rust2.gltf"),
		preload("res://Models/Gas_Tank_Rust3/Gas_tank_rust3.gltf"),
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = props_seed + 8801
	var placed: int = 0
	var attempts: int = 0
	while placed < fuel_cache_count and attempts < fuel_cache_count * 40:
		attempts += 1
		var site: Vector2 = _fuel_cache_spot(rng)
		if not site.is_finite() or not _site_ok(site, 2.0) or 1.0 - heightfield.get_normal(site.x, site.y).y > 0.18:
			continue

		var cache := FuelCache.new()
		cache.name = "FuelCache%d" % placed
		cache.position = Vector3(site.x, heightfield.get_surface_height(site.x, site.y), site.y)
		cache.rotation.y = rng.randf_range(0.0, TAU)
		cache.fuel_liters = rng.randf_range(5.0, 10.0)
		var model: Node3D = models[rng.randi_range(0, models.size() - 1)].instantiate() as Node3D
		if model == null:
			cache.free()
			continue
		model.name = "RustyTankModel"
		var model_scale: float = rng.randf_range(1.35, 1.5)
		model.position.y = model_scale
		model.scale = Vector3.ONE * model_scale
		cache.add_child(model)

		var blocker := StaticBody3D.new()
		blocker.name = "Collision"
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.2, 2.2, 5.0) * model_scale
		collision.shape = box
		collision.position.y = model_scale * 1.1
		blocker.add_child(collision)
		cache.add_child(blocker)

		var label := Label3D.new()
		label.name = "FillLabel"
		label.position = Vector3(0.0, model_scale * 2.0 + 0.35, 0.0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 32
		label.pixel_size = 0.008
		label.outline_size = 8
		label.modulate = Color("#f0dfbd")
		label.shaded = false
		cache.add_child(label)
		cache.set_fill_label(label)
		add_child(cache)
		footprints.append(Vector3(site.x, site.y, 4.5))
		placed += 1
	print("[IslandProps] %d scattered fuel tanks" % placed)


## Chooses a point just beyond a random road shoulder, where the player can find it.
func _fuel_cache_spot(rng: RandomNumberGenerator) -> Vector2:
	if heightfield.roads.is_empty():
		return Vector2(
			rng.randf_range(-heightfield.width * 0.46, heightfield.width * 0.46),
			rng.randf_range(-heightfield.depth * 0.46, heightfield.depth * 0.46)
		)
	var road: Dictionary = heightfield.roads[rng.randi_range(0, heightfield.roads.size() - 1)]
	var points: PackedVector3Array = road["points"]
	if points.size() < 2:
		return Vector2.INF
	var segment: int = rng.randi_range(0, points.size() - 2)
	var direction_3d: Vector3 = points[segment + 1] - points[segment]
	var direction := Vector2(direction_3d.x, direction_3d.z).normalized()
	if direction.is_zero_approx():
		return Vector2.INF
	var center_3d: Vector3 = points[segment].lerp(points[segment + 1], rng.randf())
	var side := Vector2(-direction.y, direction.x)
	if rng.randf() < 0.5:
		side = -side
	var offset: float = float(road["width"]) * 0.5 + rng.randf_range(7.0, 22.0)
	return Vector2(center_3d.x, center_3d.z) + side * offset


func _site_ok(site: Vector2, radius: float) -> bool:
	if road_index != null and road_index.clearance(site.x, site.y) < radius:
		return false
	var low := INF
	var high := -INF
	for k in 9:
		var p := site
		if k > 0:
			var angle := TAU * float(k) / 8.0
			p += Vector2(cos(angle), sin(angle)) * radius
		if not _free(p.x, p.y, 2.0):
			return false
		var h := heightfield.get_surface_height(p.x, p.y)
		low = minf(low, h)
		high = maxf(high, h)
	return high - low < 2.5


func _place_pumpjack(site: Vector2, yaw: float, index: int) -> void:
	var ground := heightfield.get_surface_height(site.x, site.y)
	var pumpjack := IslandPumpjack.new()
	pumpjack.name = "Pumpjack%d" % index
	pumpjack.position = Vector3(site.x, ground - 0.1, site.y)
	pumpjack.rotation = Vector3(0.0, yaw, 0.0)
	add_child(pumpjack)
	pumpjack.build(_material, _rng.randf_range(0.0, TAU))

	# A rusty storage tank beside it.
	var side := Vector2(cos(yaw + PI * 0.5), -sin(yaw + PI * 0.5))
	var tank_at := site + side * 8.0
	var tank_ground := heightfield.get_surface_height(tank_at.x, tank_at.y)
	var st := IslandMeshes.begin()
	var rust := Color(0.52, 0.34, 0.26)
	IslandMeshes.add_prism(st, Vector3.ZERO, Vector3(0.0, 4.2, 0.0), 2.3, 2.3, 12, rust, rust.darkened(0.25))
	IslandMeshes.add_cone(st, Vector3(0.0, 4.2, 0.0), 2.35, 0.6, 12, rust.lightened(0.1), rust)
	IslandMeshes.add_prism(st, Vector3(0.0, 0.0, 2.35), Vector3(0.0, 4.4, 2.35), 0.05, 0.05, 4, Color(0.3, 0.28, 0.26), Color(0.3, 0.28, 0.26))
	var tank := MeshInstance3D.new()
	tank.name = "Tank%d" % index
	tank.mesh = st.commit()
	tank.material_override = _material
	tank.position = Vector3(tank_at.x, tank_ground - 0.2, tank_at.y)
	tank.visibility_range_end = 1500.0
	add_child(tank)
	var body := StaticBody3D.new()
	body.position = tank.position + Vector3(0.0, 2.2, 0.0)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 2.3
	cylinder.height = 4.6
	shape.shape = cylinder
	body.add_child(shape)
	add_child(body)

	_barrel_cluster(site - side * 6.0, 4)
	exclusions.append(Vector3(site.x, site.y, 13.0))
	footprints.append(Vector3(site.x, site.y, 13.0))
	footprints.append(Vector3(tank_at.x, tank_at.y, 3.5))
	print("[IslandProps] Pumpjack at (%.0f, %.0f, %.0f)" % [site.x, ground, site.y])


## Drums and a broken fence ring around the water tower.
func _dress_water_tower() -> void:
	var landmarks := get_parent().get_node_or_null("Landmarks")
	if landmarks == null:
		return
	var tower := landmarks.get_node_or_null("WaterTower") as Node3D
	if tower == null:
		return
	var at := Vector2(tower.position.x, tower.position.z)
	_barrel_cluster(at + Vector2(6.0, 4.0), 4)
	_barrel_cluster(at + Vector2(-5.0, -6.5), 2)


# --- bones, fences, drums -------------------------------------------------------


func _build_bones() -> void:
	for kind in 2:
		var count := skull_count if kind == 0 else bone_count
		var transforms: Array[Transform3D] = []
		var colors: Array[Color] = []
		var attempts := 0
		while transforms.size() < count and attempts < count * 20:
			attempts += 1
			var x := _rng.randf_range(-heightfield.width * 0.48, heightfield.width * 0.48)
			var z := _rng.randf_range(-heightfield.depth * 0.48, heightfield.depth * 0.48)
			if heightfield.basin_distance(x, z) < 40.0 or not _free(x, z, 1.0):
				continue
			var normal := heightfield.get_normal(x, z)
			if 1.0 - normal.y > 0.2:
				continue
			var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, _rng.randf_range(-0.15, 0.15))
			basis = basis.scaled(Vector3.ONE * _rng.randf_range(0.85, 1.2))
			transforms.append(Transform3D(basis, Vector3(x, heightfield.get_surface_height(x, z) - 0.03, z)))
			colors.append(Color(1, 1, 1) * _rng.randf_range(0.9, 1.05))
		var mesh := IslandMeshes.cattle_skull() if kind == 0 else IslandMeshes.bones()
		_emit_cells("Skulls" if kind == 0 else "Bones", mesh, transforms, colors, 140.0, false)


## Runs of old ranch fence beside the gravel and dirt roads: posts every 3 m,
## two rails between them, some posts leaning and some rails gone.
func _build_fences() -> void:
	var posts: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	for road: Dictionary in heightfield.roads:
		if int(road["surface"]) == IslandHeightfield.Surface.PAVED:
			continue
		var points: PackedVector3Array = road["points"]
		var offset := float(road["width"]) * 0.5 + 9.0
		var index := 0
		while index < points.size() - 2:
			index += 1
			if _rng.randf() > fence_chance * 8.0:
				continue
			var side := -1.0 if _rng.randf() < 0.5 else 1.0
			var run := _rng.randf_range(40.0, 120.0)
			var line := PackedVector3Array()
			var walked := 0.0
			var since := 3.0
			var k := index
			while k < points.size() - 1 and walked < run:
				var a := points[k]
				var b := points[k + 1]
				var flat := Vector2(b.x - a.x, b.z - a.z)
				var length := flat.length()
				k += 1
				if length < 0.05:
					continue
				walked += length
				var lateral := Vector2(-flat.y, flat.x) / length * side * offset
				var samples := maxi(1, int(length / 3.0))
				for s in samples:
					since += length / float(samples)
					if since < 3.0:
						continue
					since = 0.0
					var p := Vector2(a.x, a.z).lerp(Vector2(b.x, b.z), float(s) / float(samples)) + lateral
					if not _free(p.x, p.y, 1.0):
						walked = run
						break
					line.append(Vector3(p.x, heightfield.get_surface_height(p.x, p.y), p.y))
			index = k + 20
			for n in line.size():
				var lean := _rng.randf_range(-0.04, 0.04) if _rng.randf() > 0.1 else _rng.randf_range(-0.35, 0.35)
				posts.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, lean), line[n]))
				if n == 0:
					continue
				var from := line[n - 1]
				var to := line[n]
				var span := from.distance_to(to)
				if span < 0.5 or span > 6.0:
					continue
				for height: float in [0.55, 1.05]:
					if _rng.randf() < 0.15:
						continue
					var mid := from.lerp(to, 0.5) + Vector3.UP * height
					var basis := Basis.looking_at(to - from, Vector3.UP)
					basis = basis * Basis.from_scale(Vector3(1.0, 1.0, span / 3.0))
					rails.append(Transform3D(basis, mid))
	var post_colors: Array[Color] = []
	for p in posts:
		post_colors.append(Color(1, 1, 1) * _rng.randf_range(0.85, 1.05))
	var rail_colors: Array[Color] = []
	for r in rails:
		rail_colors.append(Color(1, 1, 1) * _rng.randf_range(0.85, 1.05))
	_emit_cells("FencePosts", IslandMeshes.fence_post(), posts, post_colors, 320.0, true)
	_emit_cells("FenceRails", IslandMeshes.fence_rail(), rails, rail_colors, 320.0, true)
	print("[IslandProps] %d fence posts" % posts.size())


func _barrel_cluster(at: Vector2, count: int) -> void:
	var colors := [Color(0.62, 0.26, 0.18), Color(0.3, 0.42, 0.55), Color(0.78, 0.6, 0.22)]
	for index in count:
		var p := at + Vector2(_rng.randf_range(-1.4, 1.4), _rng.randf_range(-1.4, 1.4))
		# Drums stand beside wrecks and landmarks on purpose: only the road,
		# the camps and the range are off limits.
		if not _free(p.x, p.y, 1.0, false):
			continue
		var blocked: bool = false
		for zone: Vector3 in footprints:
			if p.distance_squared_to(Vector2(zone.x, zone.y)) < zone.z * zone.z:
				blocked = true
				break
		if blocked:
			continue
		var ground := heightfield.get_surface_height(p.x, p.y)
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU))
		var y := ground - 0.03
		if _rng.randf() < 0.2:
			basis = basis * Basis(Vector3.RIGHT, PI * 0.5)
			y = ground + 0.29
		_barrels.append(Transform3D(basis, Vector3(p.x, y, p.y)))
		_barrel_colors.append(colors[_rng.randi_range(0, colors.size() - 1)])


func _build_barrels() -> void:
	var white := IslandMeshes.barrel(Color(1, 1, 1))
	_emit_cells("Drums", white, _barrels, _barrel_colors, 300.0, true)
	var collider := CylinderMesh.new()
	collider.top_radius = 0.3
	collider.bottom_radius = 0.3
	collider.height = 0.9
	collider.radial_segments = 8
	collider.rings = 1
	var shifted: Array[Transform3D] = []
	for xform in _barrels:
		shifted.append(xform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, 0.0)))
	IslandCollision.add_trimesh(self, "DrumCollision", IslandCollision.instance_triangles(collider, shifted))
	print("[IslandProps] %d drums" % _barrels.size())


# --- helpers --------------------------------------------------------------------


## True when a point is off every road (with `margin` metres to spare), out of
## the camps, inside the basin and clear of the landmarks and props so far.
func _free(x: float, z: float, margin: float, check_taken: bool = true) -> bool:
	if heightfield.basin_distance(x, z) < 25.0 or heightfield.is_in_camp(x, z):
		return false
	if heightfield.is_on_road(x, z):
		return false
	if road_index != null and road_index.clearance(x, z) < margin:
		return false
	if not check_taken:
		return true
	for zone: Vector3 in exclusions:
		if Vector2(x - zone.x, z - zone.y).length_squared() < zone.z * zone.z:
			return false
	for zone: Vector3 in footprints:
		if Vector2(x - zone.x, z - zone.y).length_squared() < zone.z * zone.z:
			return false
	return true


## Draws instances as one MultiMeshInstance3D per square cell, each at its cell
## centre with a visibility range, like `IslandScatter._emit`.
func _emit_cells(
	node_name: String, mesh: Mesh, transforms: Array[Transform3D], colors: Array[Color],
	draw_distance: float, shadows: bool
) -> void:
	if transforms.is_empty():
		return
	var cells := {}
	for index in transforms.size():
		var origin := transforms[index].origin
		var key := Vector2i(
			int(floor((origin.x + heightfield.width * 0.5) / cell_size)),
			int(floor((origin.z + heightfield.depth * 0.5) / cell_size))
		)
		if not cells.has(key):
			cells[key] = PackedInt32Array()
		var members: PackedInt32Array = cells[key]
		members.append(index)
		cells[key] = members

	var layer := Node3D.new()
	layer.name = node_name
	add_child(layer)
	for key: Vector2i in cells:
		var members: PackedInt32Array = cells[key]
		var center := Vector3(
			-heightfield.width * 0.5 + (float(key.x) + 0.5) * cell_size,
			0.0,
			-heightfield.depth * 0.5 + (float(key.y) + 0.5) * cell_size
		)
		center.y = heightfield.get_height(center.x, center.z)
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = mesh
		multimesh.instance_count = members.size()
		for slot in members.size():
			var xform := transforms[members[slot]]
			xform.origin -= center
			multimesh.set_instance_transform(slot, xform)
			multimesh.set_instance_color(slot, colors[members[slot]])
		var instance := MultiMeshInstance3D.new()
		instance.name = "%s_%d_%d" % [node_name, key.x, key.y]
		instance.multimesh = multimesh
		instance.material_override = _material
		instance.position = center
		instance.visibility_range_end = draw_distance + cell_size * 0.7072
		instance.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		layer.add_child(instance)
