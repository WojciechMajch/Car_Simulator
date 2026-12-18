class_name IslandPois
extends Node3D
## Points of interest on the layout's sites that have a `kind`: a diner, a motel,
## a quarry, a mine entrance, a radio relay, a military checkpoint and an oil
## field. The height field already flattened each pad and keeps scatter off it;
## this builds the low-poly structures with cover for gunfights (walls, wrecks,
## containers), their collision and one abandoned wreck each.
##
## Each POI node is in GROUP with meta "loot_tier" ("common" or "rich"), so the
## LootService puts part pickups there. Site space: origin on the pad, +Z faces
## the road.

const GROUP: StringName = &"loot_sites"
## Kinds that get the better loot table.
const RICH_KINDS: Array[String] = ["checkpoint", "oil_field"]
const VIEW_RANGE: float = 700.0
const DETAIL_RANGE: float = 160.0

const SAND := Color(0.82, 0.7, 0.54, 0.0)
const CONCRETE := Color(0.78, 0.74, 0.68, 0.15)
const ROCK := Color(0.66, 0.43, 0.32, 0.0)
const OLIVE := Color(0.36, 0.38, 0.24, 0.35)
const KHAKI := Color(0.71, 0.63, 0.45, 0.0)
const RED := Color(0.7, 0.18, 0.12, 0.3)
const WHITE := Color(0.92, 0.9, 0.84, 0.2)
const TEAL := Color(0.25, 0.55, 0.55, 0.35)
const CREAM := Color(0.93, 0.86, 0.72, 0.25)
const OIL_MODELS: Array[String] = [
	"res://Models/Small_Oil_Rig/small_oil_rig.gltf",
	"res://Models/Small_Oil_Drill/small_oil_drill.gltf",
]

var heightfield: IslandHeightfield
var wreck_variations: Array[PackedScene] = []
## Footprints (x, z, radius) for the props to keep out of.
var exclusions: Array[Vector3] = []
var wrecks_placed: int = 0

var _rng := RandomNumberGenerator.new()
var _st: SurfaceTool
var _body: StaticBody3D
var _site: Node3D
var _material: ShaderMaterial


func build(field: IslandHeightfield, wrecks: Array[PackedScene]) -> void:
	heightfield = field
	wreck_variations = wrecks
	_material = ShaderMaterial.new()
	_material.shader = preload("res://scripts/world/junkyard/sheet_metal.gdshader")
	for site: Dictionary in field.sites:
		var kind := String(site.get("kind", ""))
		if kind.is_empty():
			continue
		_rng.seed = hash(String(site["name"]))
		_begin_site(site, kind)
		match kind:
			"diner": _build_diner()
			"motel": _build_motel()
			"quarry": _build_quarry()
			"mine": _build_mine()
			"radio": _build_radio()
			"checkpoint": _build_checkpoint()
			"oil_field": _build_oil_field()
			_: push_warning("IslandPois: unknown kind %s" % kind)
		_finish_site()
		exclusions.append(Vector3(float(site["x"]), float(site["z"]), float(site["radius"])))
	print("[IslandPois] %d points of interest, %d wrecks" % [exclusions.size(), wrecks_placed])


func _begin_site(site: Dictionary, kind: String) -> void:
	_site = Node3D.new()
	_site.name = String(site["name"]).to_pascal_case()
	_site.position = Vector3(float(site["x"]), float(site["height"]), float(site["z"]))
	_site.rotation.y = deg_to_rad(float(site["rotation"]))
	_site.set_meta(&"poi_kind", kind)
	_site.set_meta(&"poi_name", String(site["name"]))
	_site.set_meta(&"loot_tier", "rich" if kind in RICH_KINDS else "common")
	add_child(_site)
	_site.add_to_group(GROUP, true)
	_body = StaticBody3D.new()
	_body.name = "Collision"
	_site.add_child(_body)
	_st = IslandMeshes.begin()


func _finish_site() -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = _st.commit()
	mesh.material_override = _material
	mesh.set_instance_shader_parameter(&"corrosion_seed", float(_rng.randi() % 17))
	mesh.visibility_range_end = VIEW_RANGE
	_site.add_child(mesh)


# --- the sites -----------------------------------------------------------------

func _build_diner() -> void:
	# Long low building with a glass front to the road, a roof sign and a pole sign.
	_box(Vector3(0, 2.1, -8), Vector3(17, 4.2, 9), CREAM)
	_box(Vector3(0, 4.35, -8), Vector3(17.6, 0.3, 9.6), RED, false)
	for x: float in [-6.0, -2.5, 2.5, 6.0]:
		_box(Vector3(x, 1.9, -3.45), Vector3(2.8, 1.8, 0.12), JunkyardMeshes.GLASS, false)
	_box(Vector3(0, 1.2, -3.45), Vector3(1.4, 2.4, 0.14), JunkyardMeshes.DARK, false)
	_sign_board(Vector3(0, 5.6, -6), Vector3(7, 1.6, 0.25), "DINER", RED)
	_pole_sign(Vector3(13, 0, 11), "EAT", 8.0)
	_label("Name", "LAST CHANCE", Vector3(0, 3.6, -3.3), 0.0, 64, 0.012)
	_box(Vector3(-12, 0.8, -9), Vector3(2.2, 1.6, 1.4), Color(0.2, 0.36, 0.25, 0.5))
	_container(Vector3(-14, 0, 3), 1.2, TEAL)
	_barrels(Vector3(9.5, 0, -11), 3)
	_low_wall(Vector3(-17, 0, -14), Vector3(-17, 0, 8), 1.1)
	_wreck(Vector3(6, 0, 6), 0.4)


func _build_motel() -> void:
	# L-shaped row of rooms around the parking lot.
	_box(Vector3(-3, 1.7, -13), Vector3(24, 3.4, 7), Color(0.85, 0.66, 0.5, 0.25))
	_box(Vector3(12, 1.7, -2.5), Vector3(7, 3.4, 14), Color(0.85, 0.66, 0.5, 0.25))
	_box(Vector3(-3, 3.55, -12), Vector3(25, 0.3, 9.4), TEAL, false)
	_box(Vector3(12.8, 3.55, -2.5), Vector3(8.6, 0.3, 14), TEAL, false)
	for i in 6:
		var x := -13.0 + i * 4.0
		_box(Vector3(x, 1.1, -9.45), Vector3(1.0, 2.2, 0.12), Color(0.45, 0.25, 0.15, 0.2), false)
		_box(Vector3(x + 1.6, 1.6, -9.45), Vector3(1.4, 1.0, 0.12), JunkyardMeshes.GLASS, false)
	for i in 3:
		_box(Vector3(8.45, 1.1, -6.0 + i * 4.0), Vector3(0.12, 2.2, 1.0), Color(0.45, 0.25, 0.15, 0.2), false)
	_pole_sign(Vector3(-13, 0, 12), "MOTEL", 9.0)
	_label("Vacancy", "VACANCY", Vector3(-13, 6.6, 12.2), 0.0, 48, 0.012)
	_box(Vector3(-4, 0.5, -1), Vector3(5, 1.0, 0.6), CONCRETE)
	_container(Vector3(-17, 0, 2), 0.2, RED)
	_barrels(Vector3(4, 0, -8), 2)
	_wreck(Vector3(2, 0, 5), -1.2)


func _build_quarry() -> void:
	# Cut rock face at the back, gravel heaps, a conveyor into a crusher shed.
	for i in 4:
		_box(Vector3(-4 + i * 2.5, 3 + i * 1.6, -20 - i * 1.8), Vector3(30 - i * 3, 6 + i * 3.2, 3), ROCK.darkened(0.05 * i))
	for heap: Vector3 in [Vector3(-12, 0, -6), Vector3(-5, 0, 3), Vector3(13, 0, -4)]:
		IslandMeshes.add_cone(_st, heap, _rng.randf_range(3.5, 5.0), _rng.randf_range(2.8, 4.0), 9, SAND, SAND.darkened(0.15))
		_collide(heap + Vector3(0, 1.2, 0), Vector3(5, 2.4, 5))
	_shed(Vector3(8, 0, -12), Vector3(6, 4.5, 5), Color(0.75, 0.55, 0.2, 0.6))
	for i in 5:
		var a := Vector3(-10 + i * 3.6, 1.2 + i * 0.6, -9)
		JunkyardMeshes.rod(_st, a, a + Vector3(3.6, 0.6, 0), 0.08, JunkyardMeshes.IRON)
		JunkyardMeshes.rod(_st, a, Vector3(a.x, 0, a.z), 0.08, JunkyardMeshes.IRON)
	_box(Vector3(-1, 2.6, -9), Vector3(18, 0.15, 1.0), JunkyardMeshes.RUBBER, false)
	for block: Vector3 in [Vector3(3, 0.7, 5), Vector3(-9, 0.7, 9), Vector3(15, 0.7, 7)]:
		_box(block, Vector3(2.4, 1.4, 1.8), ROCK.lightened(0.1), true, _rng.randf_range(-0.5, 0.5))
	_container(Vector3(-15, 0, 5), 1.57, Color(0.74, 0.5, 0.2, 0.6))
	_wreck(Vector3(8, 0, 2), 2.0)


func _build_mine() -> void:
	# A rock mound with a timbered portal, rails out to the yard, ore carts.
	IslandMeshes.add_blob(_st, _rng, Vector3(0, 3, -19), Vector3(16, 9, 9), 0.25, ROCK.darkened(0.1), ROCK)
	_collide(Vector3(0, 4, -20), Vector3(26, 8, 10))
	_box(Vector3(0, 2.0, -11.2), Vector3(3.6, 4.0, 1.0), Color(0.03, 0.03, 0.03, 0.0), false)
	for x: float in [-2.1, 2.1]:
		_box(Vector3(x, 2.2, -10.6), Vector3(0.45, 4.4, 0.45), JunkyardMeshes.WOOD)
	_box(Vector3(0, 4.5, -10.6), Vector3(5.2, 0.5, 0.6), JunkyardMeshes.WOOD)
	_label("Name", "OLD BONANZA", Vector3(0, 4.5, -10.25), 0.0, 56, 0.012)
	for x: float in [-0.55, 0.55]:
		JunkyardMeshes.rod(_st, Vector3(x, 0.08, -11), Vector3(x, 0.08, 6), 0.05, JunkyardMeshes.IRON)
	for z: float in [-5.0, 1.5]:
		_box(Vector3(0, 0.75, z), Vector3(1.4, 1.1, 2.0), JunkyardMeshes.IRON)
	_shed(Vector3(-11, 0, -4), Vector3(5, 3.2, 4), Color(0.55, 0.45, 0.35, 0.7))
	_crates(Vector3(8, 0, -6), 4)
	_crates(Vector3(-6, 0, 6), 3)
	_wreck(Vector3(9, 0, 5), 0.9)


func _build_radio() -> void:
	# A tall lattice mast in red and white, a hut, a fence and a generator.
	var height := 32.0
	var legs := 4
	for leg in legs:
		var angle := TAU * leg / legs + PI / 4.0
		var base := Vector3(cos(angle), 0, sin(angle)) * 2.2 + Vector3(-6, 0, -10)
		var top := Vector3(cos(angle), 0, sin(angle)) * 0.35 + Vector3(-6, height, -10)
		for segment in 8:
			var a := base.lerp(top, segment / 8.0)
			var b := base.lerp(top, (segment + 1) / 8.0)
			JunkyardMeshes.rod(_st, a, b, 0.12, RED if segment % 2 == 0 else WHITE, 4)
	for segment in 8:
		var y := height * segment / 8.0
		var r := lerpf(2.2, 0.35, segment / 8.0) * 1.414
		JunkyardMeshes.box(_st, Vector3(-6, y + 0.1, -10), Vector3(r, 0.12, r), WHITE, PI / 4.0)
	_collide(Vector3(-6, 3, -10), Vector3(4, 6, 4))
	_box(Vector3(-6, height + 0.6, -10), Vector3(0.5, 1.2, 0.5), RED, false)
	_shed(Vector3(6, 0, -9), Vector3(5, 3.0, 4), Color(0.72, 0.72, 0.68, 0.45))
	_box(Vector3(6, 0.6, -4), Vector3(2.4, 1.2, 1.2), Color(0.75, 0.6, 0.2, 0.5))
	for i in 9:
		var x := -16.0 + i * 4.0
		JunkyardMeshes.rod(_st, Vector3(x, 0, -18), Vector3(x, 2.2, -18), 0.06, JunkyardMeshes.IRON, 4)
	JunkyardMeshes.rod(_st, Vector3(-16, 2.0, -18), Vector3(16, 2.0, -18), 0.03, JunkyardMeshes.IRON, 3)
	_crates(Vector3(10, 0, 0), 3)
	_container(Vector3(-14, 0, 1), 0.5, Color(0.55, 0.6, 0.62, 0.4))
	_wreck(Vector3(2, 0, 6), -0.4)


func _build_checkpoint() -> void:
	# Sandbag walls, jersey barriers, a guard booth with a boom, two containers
	# and a watchtower.
	_box(Vector3(9, 1.4, 6), Vector3(2.6, 2.8, 2.6), OLIVE)
	_box(Vector3(9, 2.95, 6), Vector3(3.2, 0.25, 3.2), OLIVE.darkened(0.2), false)
	JunkyardMeshes.box(_st, Vector3(3, 1.0, 9), Vector3(10, 0.18, 0.18), JunkyardMeshes.HAZARD)
	for z: float in [-2.0, 3.0]:
		_sandbags(Vector3(-12, 0, z), Vector3(-5, 0, z + 1.5))
	_sandbags(Vector3(4, 0, -4), Vector3(10, 0, -6))
	for x: float in [-10.0, -6.0, 0.0, 4.0]:
		_box(Vector3(x, 0.45, 12), Vector3(3.0, 0.9, 0.6), CONCRETE)
	_container(Vector3(-10, 0, -12), 0.0, OLIVE)
	_container(Vector3(6, 0, -14), 1.57, OLIVE.darkened(0.1))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var at := Vector3(-16 + corner.x * 1.4, 0, 8 + corner.y * 1.4)
		JunkyardMeshes.rod(_st, at, at + Vector3(0, 5.0, 0), 0.14, JunkyardMeshes.WOOD, 4)
	_box(Vector3(-16, 5.0, 8), Vector3(3.4, 0.25, 3.4), JunkyardMeshes.WOOD)
	_box(Vector3(-16, 5.6, 6.4), Vector3(3.4, 1.0, 0.3), KHAKI)
	_box(Vector3(-16, 7.4, 8), Vector3(3.8, 0.2, 3.8), OLIVE, false)
	_collide(Vector3(-16, 2.5, 8), Vector3(3, 5, 3))
	JunkyardMeshes.rod(_st, Vector3(0, 0, -7), Vector3(0, 8, -7), 0.06, WHITE, 4)
	_box(Vector3(0.7, 7.4, -7), Vector3(1.4, 0.9, 0.05), OLIVE, false)
	_label("Name", "CHECKPOINT BRAVO", Vector3(9, 2.4, 7.35), 0.0, 40, 0.01)
	_crates(Vector3(-2, 0, -12), 4)
	_wreck(Vector3(-2, 0, 6), 1.3)


func _build_oil_field() -> void:
	# The small oil rig and drill, storage tanks, pipes, barrels and a container.
	var rig := _model(OIL_MODELS[0], Vector3(-6, 0, -8), 0.3)
	if rig != null:
		_collide(Vector3(-6.7, 4.5, -8), Vector3(5.2, 9.0, 3.8), 0.3)
	var drill := _model(OIL_MODELS[1], Vector3(7, 0, -5), -0.6)
	if drill != null:
		_collide(Vector3(7, 0.9, -5), Vector3(2.6, 1.8, 1.1), -0.6)
	for tank: Vector3 in [Vector3(12, 0, -15), Vector3(4, 0, -17)]:
		IslandMeshes.add_prism(_st, tank, tank + Vector3(0, 6, 0), 2.6, 2.6, 12, Color(0.78, 0.76, 0.7, 0.5), JunkyardMeshes.IRON)
		_collide(tank + Vector3(0, 3, 0), Vector3(5.2, 6, 5.2))
	JunkyardMeshes.rod(_st, Vector3(7, 0.4, -5), Vector3(12, 0.4, -12.4), 0.15, JunkyardMeshes.IRON)
	JunkyardMeshes.rod(_st, Vector3(-6, 0.4, -8), Vector3(4, 0.4, -14.4), 0.15, JunkyardMeshes.IRON)
	_barrels(Vector3(-12, 0, 2), 5)
	_container(Vector3(14, 0, 3), 1.2, RED)
	_low_wall(Vector3(-18, 0, -18), Vector3(-18, 0, 4), 1.2)
	_wreck(Vector3(-2, 0, 7), -0.8)


# --- building blocks ---------------------------------------------------------------

## A box (site space) with collision unless `solid` is false.
func _box(center: Vector3, size: Vector3, color: Color, solid: bool = true, yaw: float = 0.0) -> void:
	JunkyardMeshes.box(_st, center, size, color, yaw)
	if solid:
		_collide(center, size, yaw)


func _collide(center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.transform = Transform3D(Basis(Vector3.UP, yaw), center)
	_body.add_child(shape)


## A corrugated shed with a dark door on the road side.
func _shed(base: Vector3, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var corners := [base + Vector3(-h.x, 0, h.z), base + Vector3(h.x, 0, h.z), base + Vector3(h.x, 0, -h.z), base + Vector3(-h.x, 0, -h.z)]
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var u := (b - a).normalized()
		var n := Vector3(u.z, 0, -u.x)
		JunkyardMeshes.sheet(_st, a, u, Vector3.UP, n, a.distance_to(b), size.y, color)
	JunkyardMeshes.box(_st, base + Vector3(0, size.y + 0.1, 0), Vector3(size.x + 0.6, 0.2, size.z + 0.6), color.darkened(0.2))
	JunkyardMeshes.box(_st, base + Vector3(0, 1.1, h.z + 0.08), Vector3(1.1, 2.2, 0.06), JunkyardMeshes.DARK)
	_collide(base + Vector3(0, size.y * 0.5, 0), size)


## A shipping container (6 x 2.6 x 2.4 m), corrugated, on the ground.
func _container(base: Vector3, yaw: float, color: Color) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var size := Vector3(6.0, 2.6, 2.4)
	JunkyardMeshes.box(_st, base + Vector3(0, size.y * 0.5, 0), size, color.darkened(0.1), yaw)
	for side: float in [-1.0, 1.0]:
		var n: Vector3 = basis * Vector3(0, 0, side)
		var u: Vector3 = basis * Vector3(side, 0, 0)
		var origin: Vector3 = base + n * (size.z * 0.5 + 0.005) - u * (size.x * 0.5)
		JunkyardMeshes.sheet(_st, origin, u, Vector3.UP, n, size.x, size.y, color, 0.0, 0.04)
	_collide(base + Vector3(0, size.y * 0.5, 0), size, yaw)


## A row of sandbags about 1.2 m high from `from` to `to`.
func _sandbags(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	var u := (to - from) / length
	var yaw := atan2(u.x, u.z) + PI / 2.0
	for row in 3:
		var at := 0.0 if row % 2 == 0 else 0.35
		while at < length - 0.3:
			JunkyardMeshes.box(_st, from + u * (at + 0.35) + Vector3(0, 0.2 + row * 0.38, 0), Vector3(0.7, 0.36, 0.45),
				KHAKI.darkened(_rng.randf_range(0.0, 0.12)), yaw)
			at += 0.72
	_collide((from + to) * 0.5 + Vector3(0, 0.6, 0), Vector3(length, 1.2, 0.5), yaw)


## A crumbling block wall.
func _low_wall(from: Vector3, to: Vector3, height: float) -> void:
	var length := from.distance_to(to)
	var u := (to - from) / length
	var yaw := atan2(u.x, u.z) + PI / 2.0
	var at := 0.0
	while at < length:
		var piece := minf(_rng.randf_range(1.6, 3.0), length - at)
		var h := height * _rng.randf_range(0.55, 1.0)
		JunkyardMeshes.box(_st, from + u * (at + piece * 0.5) + Vector3(0, h * 0.5, 0), Vector3(piece - 0.05, h, 0.3), CONCRETE, yaw)
		at += piece
	_collide((from + to) * 0.5 + Vector3(0, height * 0.35, 0), Vector3(length, height * 0.7, 0.3), yaw)


func _barrels(at: Vector3, count: int) -> void:
	for i in count:
		var spot := at + Vector3(_rng.randf_range(-1.2, 1.2), 0, _rng.randf_range(-1.2, 1.2))
		var color: Color = [RED, TEAL, OLIVE, Color(0.2, 0.3, 0.55, 0.4)][_rng.randi() % 4]
		IslandMeshes.add_prism(_st, spot, spot + Vector3(0, 0.9, 0), 0.29, 0.29, 10, color, color.darkened(0.25))
	_collide(at + Vector3(0, 0.45, 0), Vector3(2.0, 0.9, 2.0))


func _crates(at: Vector3, count: int) -> void:
	for i in count:
		var size := Vector3.ONE * _rng.randf_range(0.8, 1.2)
		var spot := at + Vector3((i % 2) * 1.2, size.y * 0.5 + (1.0 if i >= 2 else 0.0), 0)
		JunkyardMeshes.box(_st, spot, size, JunkyardMeshes.WOOD.darkened(_rng.randf_range(0.0, 0.2)), _rng.randf_range(-0.2, 0.2))
	_collide(at + Vector3(0.6, 1.0, 0), Vector3(2.4, 2.0, 1.4))


## A billboard on two posts on the roof.
func _sign_board(center: Vector3, size: Vector3, text: String, color: Color) -> void:
	for x: float in [-size.x * 0.35, size.x * 0.35]:
		JunkyardMeshes.rod(_st, center + Vector3(x, -size.y, 0), center + Vector3(x, 0, 0), 0.07, JunkyardMeshes.IRON, 4)
	JunkyardMeshes.box(_st, center, size, color)
	_label("Sign", text, center + Vector3(0, 0, size.z * 0.5 + 0.02), 0.0, 120, 0.02)


func _pole_sign(base: Vector3, text: String, height: float) -> void:
	JunkyardMeshes.rod(_st, base, base + Vector3(0, height, 0), 0.15, JunkyardMeshes.IRON, 6)
	JunkyardMeshes.box(_st, base + Vector3(0, height, 0), Vector3(4.0, 1.6, 0.3), RED)
	_label("PoleSign", text, base + Vector3(0, height, 0.17), 0.0, 120, 0.018)
	_label("PoleSignBack", text, base + Vector3(0, height, -0.17), PI, 120, 0.018)
	_collide(base + Vector3(0, 1.5, 0), Vector3(0.3, 3.0, 0.3))


func _label(label_name: String, text: String, at: Vector3, yaw: float, size: int, pixel: float) -> void:
	var label := Label3D.new()
	label.name = label_name
	label.text = text
	label.font_size = size
	label.pixel_size = pixel
	label.outline_size = maxi(6, size / 8)
	label.double_sided = false
	label.modulate = Color(0.98, 0.94, 0.84)
	label.outline_modulate = Color(0.25, 0.1, 0.05)
	label.visibility_range_end = DETAIL_RANGE * 2.0
	label.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	_site.add_child(label)


func _model(path: String, at: Vector3, yaw: float) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("IslandPois: %s missing" % path)
		return null
	var model := (load(path) as PackedScene).instantiate() as Node3D
	model.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	_site.add_child(model)
	for node: Node in model.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).visibility_range_end = VIEW_RANGE
	return model


## An abandoned wreck (searchable through the LootService), never on a road.
func _wreck(at: Vector3, yaw: float) -> void:
	if wreck_variations.is_empty():
		return
	var scene: PackedScene = wreck_variations[_rng.randi_range(0, wreck_variations.size() - 1)]
	var wreck := scene.instantiate() as AbandonedWreck
	if wreck == null:
		return
	wreck.configure(_rng.randi_range(0, 2), _rng.randi_range(0, 5), _rng.randf_range(0, 30))
	var world: Vector3 = _site.transform * at
	var basis := Basis(Vector3.UP, _site.rotation.y + yaw)
	wreck.transform = Transform3D(basis, Vector3(world.x,
		wreck.ground_offset(heightfield, Vector2(world.x, world.z), basis) - 0.04, world.z))
	wreck.set_meta(&"poi", String(_site.get_meta(&"poi_name")))
	add_child(wreck)
	wreck.add_to_group(AbandonedWreck.GROUP, true)
	wrecks_placed += 1

