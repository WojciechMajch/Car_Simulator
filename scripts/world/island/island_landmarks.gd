class_name IslandLandmarks
extends Node3D
## Three landmarks to steer by: a sandstone rock arch in the desert near the
## spawn, a water tower on the steppe beside the highway, and a red-and-white
## lighthouse on the southern coast.
##
## Each one is placed by searching outward from a target point for ground that
## is basin floor, flat enough, in the right zone and well clear of every road
## and camp, so a landmark never stands on a driving surface. Each has simple
## box or cylinder colliders of its own; nothing else's collision is touched.

var heightfield: IslandHeightfield
var road_index: IslandRoadIndex

## Where each landmark is searched from, in world metres.
@export var arch_target: Vector2 = Vector2(-2450.0, -330.0)
@export var water_tower_target: Vector2 = Vector2(-950.0, -260.0)
@export var lighthouse_target: Vector2 = Vector2(1350.0, 1700.0)

## Footprints the scatter keeps clear of, as `Vector3(x, z, radius)`.
var exclusions: Array[Vector3] = []

var _material: Material
var _lamp_material: StandardMaterial3D


func build(field: IslandHeightfield, roads: IslandRoadIndex) -> void:
	heightfield = field
	road_index = roads
	_material = IslandMaterials.load_or(
		"res://resources/materials/vegetation_toon.tres", IslandMaterials.prop(Color.WHITE, 0.8)
	)
	_lamp_material = StandardMaterial3D.new()
	_lamp_material.albedo_color = Color(1.0, 0.86, 0.55)
	_lamp_material.emission_enabled = true
	_lamp_material.emission = Color(1.0, 0.78, 0.42)
	_lamp_material.emission_energy_multiplier = 4.0

	var arch := _find_site(arch_target, 24.0, IslandZones.Zone.DESERT)
	if arch != Vector3.INF:
		_build_arch(arch)
	var tower := _find_site(water_tower_target, 9.0, IslandZones.Zone.STEPPE)
	if tower != Vector3.INF:
		_build_water_tower(tower)
	var lighthouse := _find_site(lighthouse_target, 10.0, IslandZones.Zone.COAST)
	if lighthouse != Vector3.INF:
		_build_lighthouse(lighthouse)


## Searches rings around `target` for a site of `radius` metres. Returns the
## site with `y` at the lowest ground of the footprint, or `Vector3.INF`.
func _find_site(target: Vector2, radius: float, zone: int) -> Vector3:
	var step := 15.0
	for ring in 60:
		var reach := float(ring) * step
		var count := maxi(1, int(TAU * reach / step))
		for index in count:
			var angle := TAU * float(index) / float(count)
			var x := target.x + cos(angle) * reach
			var z := target.y + sin(angle) * reach
			var site := _check_site(x, z, radius, zone)
			if site != Vector3.INF:
				return site

	push_warning("IslandLandmarks: no site found near %s." % target)
	return Vector3.INF


func _check_site(x: float, z: float, radius: float, zone: int) -> Vector3:
	if heightfield.basin_distance(x, z) < radius + 40.0:
		return Vector3.INF
	if heightfield.zones != null and heightfield.zones.dominant(x, z) != zone:
		return Vector3.INF
	if road_index.clearance(x, z) < radius + 10.0:
		return Vector3.INF

	var lowest := INF
	var highest := -INF
	for k in 9:
		var px := x
		var pz := z
		if k > 0:
			var angle := TAU * float(k) / 8.0
			px += cos(angle) * radius
			pz += sin(angle) * radius
		if heightfield.is_in_camp(px, pz) or heightfield.is_on_road(px, pz):
			return Vector3.INF
		var h := heightfield.get_height(px, pz)
		lowest = minf(lowest, h)
		highest = maxf(highest, h)
	if highest - lowest > radius * 0.25:
		return Vector3.INF

	return Vector3(x, lowest, z)


## A weathered sandstone arch: two stacked-rock pillars and a span of blobs.
func _build_arch(site: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var st := IslandMeshes.begin()
	var bands := [Color(0.8, 0.46, 0.32), Color(0.9, 0.62, 0.42), Color(0.72, 0.4, 0.3)]
	var half_span := 15.0
	var pillar_height := 17.0

	for side: float in [-1.0, 1.0]:
		var y := 0.0
		var layer := 0
		while y < pillar_height:
			var color: Color = bands[layer % bands.size()]
			var radius := Vector3(rng.randf_range(4.6, 5.6), 2.2, rng.randf_range(4.0, 4.8))
			var center := Vector3(side * half_span + rng.randf_range(-0.6, 0.6), y + 1.6, rng.randf_range(-0.5, 0.5))
			IslandMeshes.add_blob(st, rng, center, radius, 0.14, color.darkened(0.15), color)
			y += 2.8
			layer += 1

	var pieces := 11
	for index in pieces:
		var t := float(index) / float(pieces - 1)
		var angle := PI * t
		var center := Vector3(-cos(angle) * half_span, pillar_height + sin(angle) * 10.0, 0.0)
		var color: Color = bands[index % bands.size()]
		var radius := Vector3(3.6, 3.0, rng.randf_range(3.6, 4.4))
		IslandMeshes.add_blob(st, rng, center, radius, 0.16, color.darkened(0.12), color)

	var node := _place_mesh("RockArch", st.commit(), site, rng.randf_range(0.0, TAU))
	for side: float in [-1.0, 1.0]:
		_add_box_collider(node, Vector3(9.0, pillar_height + 2.0, 8.0), Vector3(side * half_span, (pillar_height + 2.0) * 0.5, 0.0))
	exclusions.append(Vector3(site.x, site.z, half_span + 8.0))


## A red water tank on four legs, high enough to see across the steppe. The car
## fits between the legs.
func _build_water_tower(site: Vector3) -> void:
	var st := IslandMeshes.begin()
	var steel := Color(0.82, 0.8, 0.76)
	var red := Color(0.86, 0.36, 0.26)
	var white := Color(0.96, 0.93, 0.86)
	var leg_base := 3.2
	var leg_top := 2.0
	var tank_bottom := 13.0

	for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]:
		var foot := Vector3(corner.x * leg_base, -1.0, corner.y * leg_base)
		var head := Vector3(corner.x * leg_top, tank_bottom, corner.y * leg_top)
		IslandMeshes.add_prism(st, foot, head, 0.26, 0.2, 5, steel, steel.darkened(0.2))
	for level: float in [4.5, 9.0]:
		var spread := lerpf(leg_base, leg_top, (level + 1.0) / (tank_bottom + 1.0))
		var ring := [Vector3(spread, level, spread), Vector3(spread, level, -spread),
			Vector3(-spread, level, -spread), Vector3(-spread, level, spread)]
		for index in 4:
			IslandMeshes.add_prism(st, ring[index], ring[(index + 1) % 4], 0.09, 0.09, 4, steel, steel)

	IslandMeshes.add_prism(st, Vector3(0, tank_bottom, 0), Vector3(0, tank_bottom + 2.4, 0), 3.4, 3.4, 14, red, red.darkened(0.15))
	IslandMeshes.add_prism(st, Vector3(0, tank_bottom + 2.4, 0), Vector3(0, tank_bottom + 3.4, 0), 3.42, 3.42, 14, white, white)
	IslandMeshes.add_prism(st, Vector3(0, tank_bottom + 3.4, 0), Vector3(0, tank_bottom + 5.6, 0), 3.4, 3.4, 14, red, red)
	IslandMeshes.add_cone(st, Vector3(0, tank_bottom + 5.6, 0), 3.8, 2.0, 14, red.darkened(0.1), red.darkened(0.3))
	IslandMeshes.add_prism(st, Vector3(0, tank_bottom - 0.6, 0), Vector3(0, tank_bottom, 0), 3.8, 3.8, 14, steel, steel.darkened(0.2))

	var node := _place_mesh("WaterTower", st.commit(), site, 0.4)
	for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]:
		var mid := Vector2(corner.x, corner.y) * (leg_base + leg_top) * 0.5
		_add_box_collider(node, Vector3(0.6, tank_bottom, 0.6), Vector3(mid.x, tank_bottom * 0.5, mid.y))
	_add_cylinder_collider(node, 3.6, 6.4, Vector3(0, tank_bottom + 3.0, 0))
	exclusions.append(Vector3(site.x, site.z, 7.0))


## A red-and-white lighthouse with a keeper's hut and a glowing lantern.
func _build_lighthouse(site: Vector3) -> void:
	var st := IslandMeshes.begin()
	var red := Color(0.86, 0.26, 0.22)
	var white := Color(0.97, 0.95, 0.9)
	var bands := 6
	var tower_height := 24.0

	for index in bands:
		var y0 := tower_height * float(index) / float(bands)
		var y1 := tower_height * float(index + 1) / float(bands)
		var r0 := lerpf(2.7, 1.75, y0 / tower_height)
		var r1 := lerpf(2.7, 1.75, y1 / tower_height)
		var color := red if index % 2 == 1 else white
		IslandMeshes.add_prism(st, Vector3(0, y0 - (1.0 if index == 0 else 0.0), 0), Vector3(0, y1, 0), r0, r1, 14, color, color.darkened(0.08))

	var dark := Color(0.2, 0.2, 0.24)
	IslandMeshes.add_prism(st, Vector3(0, tower_height, 0), Vector3(0, tower_height + 0.45, 0), 2.6, 2.6, 14, dark, dark)
	IslandMeshes.add_cone(st, Vector3(0, tower_height + 2.7, 0), 1.9, 1.8, 14, red, red.darkened(0.25))

	# Keeper's hut beside the tower.
	IslandMeshes.add_box(st, Vector3(5.2, 1.0, 0.0), Vector3(5.5, 4.0, 4.6), white)
	IslandMeshes.add_box(st, Vector3(5.2, 3.25, 0.0), Vector3(6.0, 0.5, 5.1), red.darkened(0.1))

	var node := _place_mesh("Lighthouse", st.commit(), site, 1.1)

	var lantern_st := IslandMeshes.begin()
	IslandMeshes.add_prism(lantern_st, Vector3(0, tower_height + 0.45, 0), Vector3(0, tower_height + 2.7, 0), 1.45, 1.45, 10, Color.WHITE, Color.WHITE)
	var lantern := MeshInstance3D.new()
	lantern.name = "Lantern"
	lantern.mesh = lantern_st.commit()
	lantern.material_override = _lamp_material
	lantern.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(lantern)

	_add_cylinder_collider(node, 2.7, tower_height + 1.0, Vector3(0, tower_height * 0.5 - 0.5, 0))
	_add_box_collider(node, Vector3(5.5, 4.0, 4.6), Vector3(5.2, 1.0, 0.0))
	exclusions.append(Vector3(site.x, site.z, 12.0))


func _place_mesh(node_name: String, mesh: Mesh, site: Vector3, yaw: float) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = site
	node.rotation = Vector3(0.0, yaw, 0.0)
	add_child(node)

	var instance := MeshInstance3D.new()
	instance.name = "Mesh"
	instance.mesh = mesh
	instance.material_override = _material
	node.add_child(instance)

	print("[IslandLandmarks] %s at (%.0f, %.0f, %.0f), road clearance %.0f m" % [
		node_name, site.x, site.y, site.z, road_index.clearance(site.x, site.z),
	])
	return node


func _add_box_collider(parent: Node3D, size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)


func _add_cylinder_collider(parent: Node3D, radius: float, height: float, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = height
	shape.shape = cylinder
	body.add_child(shape)
	parent.add_child(body)
