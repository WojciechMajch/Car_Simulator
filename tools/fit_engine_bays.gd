extends SceneTree
## Measures every hooded car's engine bay and fits each allowed engine type
## into it. Run headless:
##   godot --headless --path . -s tools/fit_engine_bays.gd
## Writes resources/vehicles/engine_fits/<car>.tres (VehicleEngineFit) and
## prints one "BAY <car> <centre> <size>" line per car for its EngineBay marker.
##
## The bay, in car_model space (+X is forward):
## - length: from the firewall (the hood's rear edge) to just behind the grille;
## - width: between the front wheels' inner faces, centred on the car's axis;
## - height: from the front axle (frame and engine mounts) up to the underside
##   of the closed hood, found by casting rays at the hood's triangles.
## Every engine type allowed in a car gets the same scale (the largest that
## lets the biggest allowed engine fit), so smaller engines look smaller. Each
## engine stands on the bay floor, its back FIREWALL_GAP in front of the
## firewall, its block (the crankshaft) on the car's centre line.

const FIT_DIR := "res://resources/vehicles/engine_fits/"
const ENGINES := {
	&"i3": "res://Models/Inline_3_Engine/Inline_3_Engine.gltf",
	&"i4": "res://Models/Inline_4_Engine/Inline_4_Engine.gltf",
	&"i6": "res://Models/Inline_6_Engine/Inline_6_Engine.gltf",
	&"v6": "res://Models/V6_Engine/V6_Engine.gltf",
	&"v8": "res://Models/V8_Engine/V8_Engine.gltf",
}
## Engine types per car; the first is the one it ships with.
const CARS := {
	"billiard": [&"i3", &"i4"],
	"volkswerk_passant": [&"i4", &"i3", &"i6"],
	"crawford_homestead": [&"i6", &"i4", &"v6"],
	"kingsley_eldoro": [&"i6", &"v6", &"v8"],
	"kingsley_boulevard": [&"v8", &"v6", &"i6"],
	"chevelle_impaler": [&"v6", &"i6", &"v8"],
	"chevelle_outrider": [&"v8", &"v6"],
	"duke_contender": [&"v8", &"v6"],
	"rancher": [&"v8", &"i6", &"v6"],
}
const MARGIN: float = 0.04
## Engine back to firewall.
const FIREWALL_GAP: float = 0.015
const HOOD_CLEARANCE: float = 0.03
const FILL: float = 0.97


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FIT_DIR))
	for car: String in CARS:
		var scene := (load("res://vehicles/%s.tscn" % car) as PackedScene).instantiate() as Node3D
		root.add_child(scene)
		var model := scene.get_node(^"car_model") as Node3D
		var bay: AABB = measure_bay(scene, model)
		var axis: float = bay.get_center().z
		var sizes: Dictionary = {}
		var cranks: Dictionary = {}
		var scale: float = INF
		for type: StringName in CARS[car]:
			var box: AABB = engine_bounds(ENGINES[type])
			var crank: float = engine_bounds(ENGINES[type], "Engine_Block").get_center().z
			sizes[type] = box
			cranks[type] = crank
			# Centred on the block, the wider side of the engine sets the width.
			var half: float = maxf(crank - box.position.z, box.end.z - crank)
			scale = minf(scale, minf(minf(bay.size.x / box.size.x, bay.size.y / box.size.y), bay.size.z * 0.5 / half) * FILL)
		var fit := VehicleEngineFit.new()
		for type: StringName in CARS[car]:
			var box: AABB = sizes[type]
			var origin := Vector3(bay.position.x + FIREWALL_GAP - box.position.x * scale,
				bay.position.y + 0.005 - box.position.y * scale, axis - float(cranks[type]) * scale)
			fit.mounts[type] = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale), origin)
		ResourceSaver.save(fit, FIT_DIR + car + ".tres")
		print("BAY %s %s %s scale %.3f" % [car, _v(bay.get_center()), _v(bay.size), scale])
		scene.free()
	quit()


static func _v(v: Vector3) -> String:
	return "%.3f,%.3f,%.3f" % [v.x, v.y, v.z]


## Bounds of an engine model at scale 1, in its own space (only meshes named
## `only`, if given).
static func engine_bounds(path: String, only: String = "") -> AABB:
	var engine := (load(path) as PackedScene).instantiate() as Node3D
	var box := AABB()
	for node: Node in engine.find_children("*", "MeshInstance3D", true, false):
		if not only.is_empty() and String(node.name) != only:
			continue
		var mesh := node as MeshInstance3D
		var local := Transform3D.IDENTITY
		var walk: Node = mesh
		while walk != engine:
			local = (walk as Node3D).transform * local
			walk = walk.get_parent()
		var part: AABB = local * mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	engine.free()
	return box


## The engine bay of a car scene, in car_model space.
static func measure_bay(scene: Node3D, model: Node3D) -> AABB:
	var hood := (scene.get_node(^"Hood") as VehicleHood).hood_mesh as MeshInstance3D
	if hood == null:
		hood = model.find_child("Hood", true, false) as MeshInstance3D
	var to_model: Transform3D = _relative(hood, model)
	var hood_box: AABB = to_model * hood.get_aabb()
	var front: Array[AABB] = []
	for wheel: Node3D in scene.get("wheels"):
		front.append(_bounds_in(wheel, model))
	front.sort_custom(func(a: AABB, b: AABB) -> bool: return a.get_center().x > b.get_center().x)
	front = front.slice(0, 2)
	var z_mid: float = (front[0].get_center().z + front[1].get_center().z) * 0.5
	var inner: float = INF
	for wheel: AABB in front:
		inner = minf(inner, wheel.position.z - z_mid if wheel.get_center().z > z_mid else z_mid - wheel.end.z)
	var axle: float = (front[0].get_center().y + front[1].get_center().y) * 0.5
	var nose: float = hood_box.end.x
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		if String(node.name).to_lower().begins_with("gril"):
			nose = minf(nose, _bounds_in(node as Node3D, model).position.x)
	# The bay starts at the firewall: the box's back face is the firewall.
	var x0: float = firewall_x(hood_box)
	var x1: float = nose - MARGIN
	var half: float = minf(inner - MARGIN, hood_box.size.z * 0.5 * 0.85 - absf(z_mid - hood_box.get_center().z))
	var top: float = hood_underside(hood, to_model, Rect2(x0, z_mid - half, x1 - x0, half * 2.0)) - HOOD_CLEARANCE
	return AABB(Vector3(x0, axle, z_mid - half), Vector3(x1 - x0, top - axle, half * 2.0))


## The firewall's x: the rear edge of the closed hood.
static func firewall_x(hood_box: AABB) -> float:
	return hood_box.position.x


## Lowest point of the closed hood over `area` (x, z), by vertical rays.
static func hood_underside(hood: MeshInstance3D, to_model: Transform3D, area: Rect2) -> float:
	var faces: PackedVector3Array = hood.mesh.get_faces()
	for i in faces.size():
		faces[i] = to_model * faces[i]
	var lowest: float = INF
	for ix in 9:
		for iz in 9:
			var x: float = area.position.x + area.size.x * ix / 8.0
			var z: float = area.position.y + area.size.y * iz / 8.0
			for t in range(0, faces.size(), 3):
				var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(x, 50.0, z), Vector3.DOWN,
					faces[t], faces[t + 1], faces[t + 2])
				if hit != null:
					lowest = minf(lowest, (hit as Vector3).y)
	return lowest


static func _bounds_in(node: Node3D, top: Node3D) -> AABB:
	var box := AABB()
	var meshes: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for each: Node in meshes:
		var mesh := each as MeshInstance3D
		var part: AABB = _relative(mesh, top) * mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	return box


static func _relative(node: Node3D, top: Node3D) -> Transform3D:
	var out := Transform3D.IDENTITY
	while node != null and node != top:
		out = node.transform * out
		node = node.get_parent() as Node3D
	return out
