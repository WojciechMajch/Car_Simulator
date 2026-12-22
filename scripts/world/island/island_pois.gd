class_name IslandPois
extends Node3D
## Static site geometry is batched in local space with +Z facing out.
## Gameplay wrecks and loot targets outlive changes to the visual meshes.

const GROUP: StringName = &"loot_sites"
## Kinds that get the better loot table.
const RICH_KINDS: Array[String] = ["checkpoint", "oil_field", "bunker", "mine", "airstrip", "truck_stop"]
## Kinds that also draw metal scrap (ScrapSpawnManager) instead of only part pickups.
const LANDMARK_KINDS: Array[String] = ["fuel", "gas_ruin", "shed_ruin"]
const RUIN_KINDS: Array[String] = ["gas_ruin", "shed_ruin", "sealed_tunnel", "cliff_end"]
const RUST := Color(0.62, 0.32, 0.18, 0.9)
const LAMP := Color("ffcb83")
const SOLAR := Color(0.12, 0.17, 0.32, 0.1)
const ADOBE := Color(0.87, 0.68, 0.48, 0.0)
const SALT := Color(0.94, 0.91, 0.84, 0.0)
const VIEW_RANGE: float = 4500.0
const DETAIL_RANGE: float = 160.0

const SAND := Color(0.906, 0.733, 0.545, 0.0)
const SPOIL := Color(0.85, 0.62, 0.42, 0.0)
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
var _glow: SurfaceTool
var _glow_material: StandardMaterial3D


func build(field: IslandHeightfield, wrecks: Array[PackedScene]) -> void:
	heightfield = field
	wreck_variations = wrecks
	_material = SalvageMeshes.material()
	_glow_material = StandardMaterial3D.new()
	_glow_material.vertex_color_use_as_albedo = true
	_glow_material.vertex_color_is_srgb = true
	_glow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ruins := IslandRuins.new()
	for site: Dictionary in field.sites:
		var kind := String(site.get("kind", ""))
		if kind.is_empty():
			continue
		_rng.seed = hash(String(site["name"]))
		_begin_site(site, kind)
		match kind:
			"house": _homestead()
			"ship": _ship()
			"town": _town()
			"mill": _mill()
			"fuel": _fuel()
			"pileup": _pileup()
			"diner": _build_diner()
			"motel": _build_motel()
			"quarry": _build_quarry()
			"mine", "tunnel", "bunker": _passage(kind)
			"radio": _build_radio()
			"checkpoint": _build_checkpoint()
			"oil_field": _build_oil_field()
			"airstrip": _airstrip()
			"truck_stop": _truck_stop()
			"solar": _solar_farm()
			"drive_in": _drive_in()
			"mission": _mission()
			"gas_ruin", "shed_ruin", "sealed_tunnel", "cliff_end":
				ruins.build(kind, _site)
				_ruin_yard(kind)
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
	if kind in LANDMARK_KINDS:
		_site.add_to_group(&"salvage_landmarks", true)
	elif kind != "tunnel":
		_site.add_to_group(GROUP, true)
	_body = StaticBody3D.new()
	_body.name = "Collision"
	_site.add_child(_body)
	_st = IslandMeshes.begin()
	_glow = null


func _finish_site() -> void:
	if _glow != null:
		var glow := MeshInstance3D.new()
		glow.name = "Glow"
		glow.mesh = _glow.commit()
		glow.material_override = _glow_material
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow.visibility_range_end = 900.0
		_site.add_child(glow)
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = _st.commit()
	mesh.material_override = _material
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
	# Roof clutter, picnic tables under the lamps, planters to duck behind.
	_box(Vector3(-5, 4.95, -9), Vector3(1.8, 0.9, 1.4), JunkyardMeshes.IRON)
	JunkyardMeshes.rod(_st, Vector3(5.5, 4.4, -10), Vector3(5.5, 6.0, -10), 0.28, JunkyardMeshes.IRON, 8)
	for x: float in [-9.0, 0.0]:
		_picnic_table(Vector3(x, 0, 2.5), 0.3 - x * 0.05)
	for x: float in [-7.0, 9.0]:
		_planter(Vector3(x, 0, 11), 0.0)
	_neon(Vector3(0, 6.55, -5.8), Vector3(7.2, 0.12, 0.12), RED)
	_neon(Vector3(0, 4.62, -3.15), Vector3(17.4, 0.12, 0.12), TEAL)
	_lamp_post(Vector3(-13, 0, 10), 0.0)
	_lamp_post(Vector3(11, 0, 1), PI)
	_wreck(Vector3(-18, 0, 14), 1.9)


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
	# The dry pool, the covered walk and the ice machine.
	for edge: Array in [[Vector3(-4, 0.25, 9.4), Vector3(9, 0.5, 0.6)], [Vector3(-4, 0.25, 3.6), Vector3(9, 0.5, 0.6)],
			[Vector3(-8.2, 0.25, 6.5), Vector3(0.6, 0.5, 5.2)], [Vector3(0.2, 0.25, 6.5), Vector3(0.6, 0.5, 5.2)]]:
		_box(edge[0], edge[1], CREAM)
	_box(Vector3(-4, 0.03, 6.5), Vector3(7.8, 0.06, 5.2), TEAL.lightened(0.2), false)
	for i in 7:
		_box(Vector3(-14.5 + i * 4.0, 1.7, -7.5), Vector3(0.18, 3.4, 0.18), WHITE)
	_box(Vector3(7.4, 1.0, 1.5), Vector3(0.9, 2.0, 1.2), Color(0.75, 0.82, 0.86, 0.3))
	_neon(Vector3(-13, 8.0, 12.25), Vector3(4.2, 0.12, 0.12), TEAL)
	_lamp_post(Vector3(-15, 0, -4), 0.0)
	_lamp_post(Vector3(6, 0, 12), PI)
	_wreck(Vector3(-12, 0, -3), 0.15)


func _build_quarry() -> void:
	# Cut rock face at the back, gravel heaps, a conveyor into a crusher shed.
	for i in 4:
		_box(Vector3(-4 + i * 2.5, 3 + i * 1.6, -20 - i * 1.8), Vector3(30 - i * 3, 6 + i * 3.2, 3), ROCK.darkened(0.05 * i))
	for heap: Vector3 in [Vector3(-12, 0, -6), Vector3(-5, 0, 3), Vector3(13, 0, -4)]:
		IslandMeshes.add_cone(_st, heap, _rng.randf_range(3.5, 5.0), _rng.randf_range(2.8, 4.0), 9, SPOIL, Color(0.71, 0.5, 0.345, 0.0))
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
	_dumper(Vector3(16, 0, 14), 2.5)
	_low_wall(Vector3(-20, 0, 12), Vector3(-10, 0, 15), 1.3)
	_lamp_post(Vector3(1, 0, -5), 0.0)
	_lamp_post(Vector3(-17, 0, -1), PI * 0.5)
	_crates(Vector3(11, 0, -8), 3)


# Successive contours form a continuous rock roof. Leave the low middle
# panels out of the front (and rear on the highway) for the actual bore.
func _ridge(span: float, front: float, rear: float, width: float, ceiling: float, through: bool) -> void:
	var rock := IslandMeshes.begin()
	var last := PackedVector3Array()
	var middle := (front + rear) * 0.5
	var scale := (front - rear) * 0.5
	var bands := [0.0, 0.12, 0.28, 0.54, 0.65, 0.9, 1.0]
	var offsets := [-1.0, -0.78, -0.57, -0.36, -0.18, -width/span, width/span, 0.21, 0.34, 0.54, 0.71, 0.88, 1.0]
	var peak := span * (0.74 if through else 0.6)
	var contour := PackedFloat32Array()
	for u: float in offsets:
		contour.append(_rng.randf_range(0.65, 1.1) * (1.0 - absf(u) * 0.85))
	for j in bands.size():
		var row := PackedVector3Array()
		for i in offsets.size():
			var u: float = offsets[i]
			var edge := i == 0 or i == offsets.size() - 1
			var mouth := i in [5, 6]
			var x := u * span
			var z := middle + scale * (1.0 - 2.0 * float(bands[j]))
			var y := ceiling + 1.0 + peak * sin(PI * float(bands[j])) * contour[i]
			if not mouth:
				x += _rng.randf_range(-0.035, 0.035) * span
				z += _rng.randf_range(-0.09, 0.09) * scale
				y *= _rng.randf_range(0.72, 1.23)
			if edge:
				y = -3.0
			row.append(Vector3(x, y, z))
		if j > 0:
			for i in row.size() - 1:
				_face(rock, last[i], last[i+1], row[i+1], row[i], Color("c9764a"), Vector3.UP)
		if j == 0 or j == bands.size() - 1:
			var normal := Vector3.BACK if j == 0 else Vector3.FORWARD
			for i in row.size() - 1:
				if i == 5 and (through or j == 0):
					continue
				var a := row[i]
				var b := row[i+1]
				var c := Vector3(b.x, -2, b.z)
				var d := Vector3(a.x, -2, a.z)
				d += normal * (0.85 if i in [5, 6] else span * 0.09)
				c += normal * (0.85 if i in [4, 5] else span * 0.09)
				_face(rock, a, b, c, d, Color("a3573a"), normal)
		last = row
	var shell := MeshInstance3D.new()
	shell.mesh = rock.commit()
	shell.material_override = IslandMaterials.load_or(IslandMaterials.TERRAIN, null)
	_site.add_child(shell)
	IslandCollision.add_trimesh(_site, "Outcrop", shell.mesh.get_faces())


func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, normal: Vector3) -> void:
	IslandMeshes._tri(st, a, b, c, tint, normal)
	IslandMeshes._tri(st, a, c, d, tint.darkened(0.055), normal)


func _passage(kind: String) -> void:
	var highway := kind == "tunnel"
	var mine := kind == "mine"
	var copper := _site.name == &"Copperhead"
	var w := 13.0 if highway else (3.4 if copper else 2.8)
	var h := 10.0 if highway else 4.4
	var entry := 90 if highway else -10
	var end := -90 if highway else -58
	var spacing := 10 if highway else 4
	var frame := JunkyardMeshes.WOOD if mine and not copper else JunkyardMeshes.IRON
	var lining := ROCK.darkened(0.4) if mine else CONCRETE.darkened(0.4)
	_ridge(166 if highway else 52, entry, end if highway else end - 7, w, h, highway)
	for z in range(end, entry, spacing):
		var mid := z + spacing * 0.5
		var tint := lining.darkened(_rng.randf_range(0.02, 0.17))
		_box(Vector3(0, h + 0.53, mid), Vector3(w * 2 + 2, 1.06, spacing), tint)
		for side: int in [-1, 1]:
			_box(Vector3(side * (w + 0.5), h * 0.5, mid), Vector3(1, h, spacing), tint)
			_box(Vector3(side * (w - 0.17), h * 0.5, z), Vector3(0.38, h, 0.42), frame)
			JunkyardMeshes.rod(_st, Vector3(side * (w - 0.2), h * 0.73, z),
				Vector3(side * (w - h * 0.25), h - 0.18, z), 0.2, frame, 4)
			if highway:
				_box(Vector3(side * (w - 0.035), 1.35, mid), Vector3(0.09, 0.32, spacing), RED, false)
				_box(Vector3(side * (w - 0.62), 0.16, mid), Vector3(1.25, 0.32, spacing), CONCRETE)
		_box(Vector3(0, h - 0.15, z), Vector3(w * 2, 0.32, 0.45), frame)
		if (z - end) % (spacing * 2) == 0:
			_fixture(Vector3(0, h - 0.38, mid), highway)
	for y in [0.52, 0.74]:
		JunkyardMeshes.rod(_st, Vector3(w - 0.43, y, end), Vector3(w - 0.43, y, entry), 0.09, frame)
	for side: int in [-1, 1]:
		var z := end if side < 0 else entry
		if side < 0 and not highway:
			_box(Vector3(0, h * 0.5, z), Vector3(w * 2, h, 0.5), lining)
			_crates(Vector3(-1, 0, z + 2), 3)
			continue
		var trim := frame if mine else CONCRETE
		if highway:
			for flank: int in [-1, 1]:
				for i in 4:
					var height := 9.5 - i * 1.95
					var at := Vector3(flank * (w + 3.4 + i * 2.4), height * 0.5, z + side * (0.6 + i * 0.6))
					_box(at, Vector3(2.4, height, 3.2), CONCRETE.darkened(0.12 * (i % 2)))
					_box(at + Vector3.UP * height * 0.5, Vector3(2.46, 0.32, 3.48), JunkyardMeshes.IRON, false)
		for flank: int in [-1, 1]:
			_box(Vector3(flank * (w + 0.8), h * 0.5, z), Vector3(2.6, h, 3.2), trim)
			_box(Vector3(flank * (w + 0.8), 0.6, z), Vector3(3.1, 1.2, 3.7), JunkyardMeshes.IRON)
			for k in 5:
				_box(Vector3(flank * w, 1.5 + k * 0.43, z + side * 1.65), Vector3(0.7, 0.28, 0.14),
					JunkyardMeshes.HAZARD if k % 2 == 0 else JunkyardMeshes.DARK, false)
		_box(Vector3(0, h + 0.64, z), Vector3(w * 2 + 5, 2, 3.3), trim)
		_box(Vector3(0, h + 1.73, z), Vector3(w * 2 + 6, 0.32, 4), frame)
		_box(Vector3(0, h + 0.57, z + side * 1.72), Vector3(7, 1.31, 0.2), OLIVE, false)
		_label("Portal", String(_site.get_meta(&"poi_name")).to_upper(), Vector3(0, h + 0.57, z + side * 1.85),
			PI if side < 0 else 0.0, 54, 0.012)
	if mine:
		_mine_yard(copper)
	elif highway:
		for z in [-62, 33, 72]:
			_box(Vector3(-12.2, 1.23, z), Vector3(0.95, 1.82, 1.5), OLIVE)
			_box(Vector3(-11.7, 1.38, z), Vector3(0.12, 0.56, 1), JunkyardMeshes.IRON, false)
			_crates(Vector3(10.3, 0, z - 2), 1)
	else:
		_container(Vector3(-10, 0, 4), 0.56, OLIVE)
		_sandbags(Vector3(3, 0, 4), Vector3(10, 0, 4))
		_barrels(Vector3(1.3, 0, -32), 2)
		_sandbags(Vector3(-12, 0, 13), Vector3(-5, 0, 15))
		_hedgehog(Vector3(4, 0, 17))
		_hedgehog(Vector3(9, 0, 16))
		_tent(Vector3(14, 0, 9), OLIVE)
		_lamp_post(Vector3(-5, 0, 3), PI * 0.5)
		_wreck(Vector3(-13, 0, 21), 1.1)


func _fixture(at: Vector3, highway: bool) -> void:
	_box(at, Vector3(2.3, 0.25, 0.62), JunkyardMeshes.IRON, false)
	_box(at + Vector3.DOWN * 0.15, Vector3(2, 0.1, 0.48), JunkyardMeshes.CREAM, false)
	var light := OmniLight3D.new()
	light.position = at + Vector3.DOWN * 0.58
	light.light_color = Color("ffcb83")
	light.light_energy = 5 if highway else 2
	light.omni_range = 16 if highway else 6
	light.distance_fade_enabled = true
	light.distance_fade_begin = 135
	_site.add_child(light)


func _mine_yard(copper: bool) -> void:
	for z in range(-56, 24):
		_box(Vector3(0, 0.045, z), Vector3(1.84, 0.09, 0.24), JunkyardMeshes.WOOD, false)
	for side: int in [-1, 1]:
		_box(Vector3(side * 0.56, 0.13, -16), Vector3(0.1, 0.12, 80), JunkyardMeshes.IRON, false)
	for z in [3, 5.6, -40]:
		var center := Vector3(0, 0, z)
		var rust := Color(0.58, 0.28, 0.14, 0.85)
		_box(center + Vector3.UP * 0.58, Vector3(1.4, 0.22, 2), JunkyardMeshes.IRON, false)
		_collide(center + Vector3.UP * 0.82, Vector3(1.42, 1.6, 2))
		for s: int in [-1, 1]:
			for x: int in [-1, 1]:
				var hub := center + Vector3(0.56 * x, 0.39, 0.65 * s)
				JunkyardMeshes.rod(_st, hub - Vector3.RIGHT * 0.1, hub + Vector3.RIGHT * 0.1, 0.23, JunkyardMeshes.DARK, 10)
			_box(center + Vector3(s * 0.67, 1.12, 0), Vector3(0.08, 1, 2), rust, false)
			_box(center + Vector3(0, 1.12, s * 0.97), Vector3(1.4, 1, 0.08), rust, false)
			_box(center + Vector3(s * 0.68, 1.62, 0), Vector3(0.14, 0.1, 2.1), JunkyardMeshes.IRON, false)
	_shed(Vector3(-14, 0, 6), Vector3(8, 4, 6), KHAKI)
	_crates(Vector3(-9, 0, 9), 4)
	_barrels(Vector3(8, 0, -3), 3)
	for i in 12:
		var at := Vector3(_rng.randf_range(12, 22), 0, _rng.randf_range(-5, 5))
		IslandMeshes.add_cone(_st, at, _rng.randf_range(1, 3), _rng.randf_range(1, 3), 7, ROCK, SAND)
	if copper:
		var crane := MeshInstance3D.new()
		crane.mesh = JunkyardMeshes.crane(RED, 7, 10, 3)
		crane.position = Vector3(7, 0, 10)
		crane.material_override = _material
		_site.add_child(crane)
		_collide(Vector3(7, 3, 10), Vector3(2, 6, 2))
	else:
		_container(Vector3(11, 0, 14), 0.35, TEAL)
	_wreck(Vector3(-9, 0, 18), 0.9)
	_low_wall(Vector3(14, 0, 9), Vector3(20, 0, 16), 1.2)
	_lamp_post(Vector3(-6, 0, 2), PI * 0.5)
	_lamp_post(Vector3(5, 0, 18), PI)


func _house(base: Vector3, half: float, tint: Color, damaged: bool) -> void:
	var depth := 3.0 + half * 0.24
	var eaves := 3.25
	var roof := JunkyardMeshes.IRON if damaged else RED
	_box(base + Vector3(0, 0.05, 0), Vector3(half * 2 + 0.5, 0.1, depth * 2 + 0.6), CONCRETE)
	_box(base + Vector3(0, 1.65, -depth), Vector3(half * 2, 3.3, 0.2), tint)
	for side: int in [-1, 1]:
		var x := side * half
		_box(base + Vector3(x, 1.65, 0), Vector3(0.2, 3.3, depth * 2), tint)
		var lower := base + Vector3(x, eaves, -depth)
		var upper := base + Vector3(0, eaves + 1.6, -depth)
		var slope := (upper - lower).normalized()
		var outward := Vector3(-slope.y * signf(slope.x), absf(slope.x), 0)
		var length := lower.distance_to(upper)
		var roof_angle := atan2(slope.y, slope.x)
		var roof_shape := CollisionShape3D.new()
		var roof_panel := BoxShape3D.new()
		roof_panel.size = Vector3(length + 0.42, 0.1, depth * 2 + 1)
		roof_shape.shape = roof_panel
		roof_shape.rotation.z = roof_angle
		roof_shape.position = lower.lerp(upper, 0.5) + Vector3.BACK * depth - slope * 0.2
		_body.add_child(roof_shape)
		var count := ceili(depth * 1.55)
		var sheet := (depth * 2 + 1.0) / count
		for i in count:
			if damaged and side > 0 and i in [1, 2]:
				continue
			var start := lower + Vector3.BACK * (sheet * i - 0.5) - slope * 0.45
			JunkyardMeshes.sheet(_st, start, Vector3.BACK, slope, outward, sheet, length + 0.5,
				roof.darkened(_rng.randf_range(0.0, 0.22)))
			_face(_st, start, start + Vector3.BACK * sheet, start + Vector3.BACK * sheet + slope * (length + 0.5),
				start + slope * (length + 0.5), JunkyardMeshes.WOOD, -outward)
		for z in [-depth, 0.0, depth]:
			JunkyardMeshes.rod(_st, base + Vector3(x, eaves, z), base + Vector3(0, eaves + 1.6, z),
				0.15, JunkyardMeshes.WOOD, 4)
		# Lintel and sill leave an open window on either side of the door.
		var front := base + Vector3(side * (half + 0.8) * 0.5, 0, depth)
		_box(front + Vector3.UP * 0.58, Vector3(half - 0.8, 1.16, 0.2), tint)
		_box(front + Vector3.UP * 2.92, Vector3(half - 0.8, 0.76, 0.2), tint)
		for flank: int in [-1, 1]:
			var panel := (half - 2.8) * 0.5
			_box(front + Vector3(flank * (1 + panel * 0.5), 1.85, 0), Vector3(panel, 1.38, 0.2), tint)
			_box(front + Vector3(flank, 1.85, 0), Vector3(0.13, 1.55, 0.31), roof, false)
		for y in [1.16, 2.54]:
			_box(front + Vector3.UP * y, Vector3(2.28, 0.13, 0.36), roof, false)
		if damaged and side < 0:
			JunkyardMeshes.rod(_st, front + Vector3(-1, 1.2, 0.25), front + Vector3(1, 2.4, 0.25), 0.19, JunkyardMeshes.WOOD, 4)
		_box(base + Vector3(side * 0.8, 1.32, depth), Vector3(0.16, 2.64, 0.34), roof, false)
		_box(base + Vector3(x, 1.66, depth + 1.65), Vector3(0.17, 3.32, 0.17), JunkyardMeshes.WOOD)
		_box(base + Vector3(x, 1.66, depth), Vector3(0.26, 3.32, 0.26), roof, false)
		var gable := base + Vector3(0, eaves, depth * side)
		IslandMeshes._tri(_st, gable + Vector3.LEFT * half, gable + Vector3.RIGHT * half,
			gable + Vector3.UP * 1.6, tint, Vector3.BACK * side)
	_box(base + Vector3(0, 2.92, depth), Vector3(1.6, 0.76, 0.22), tint)
	_box(base + Vector3(0, eaves, depth + 0.9), Vector3(half * 2 + 0.7, 0.16, 2.1), roof)
	_box(base + Vector3(0, 4.86, 0), Vector3(0.28, 0.16, depth * 2 + 1.2), roof, false)
	_box(base + Vector3(half * 0.55, 2.72, -depth + 1), Vector3(0.75, 5.44, 0.84), ROCK)
	_box(base + Vector3(half * 0.55, 5.43, -depth + 1), Vector3(0.9, 0.3, 1), JunkyardMeshes.IRON, false)
	_crates(base + Vector3(-half + 1.2, 0.1, -depth + 1.2), 3)
	_box(base + Vector3(0, 0.95, -depth + 0.65), Vector3(2.4, 0.15, 1), JunkyardMeshes.WOOD)
	for side: int in [-1, 1]:
		_box(base + Vector3(side, 0.52, -depth + 0.65), Vector3(0.13, 0.84, 0.6), JunkyardMeshes.IRON, false)


func _town() -> void:
	if _site.name == &"KilnRow":
		_house(Vector3(-16, 0, -6), 6, KHAKI, true)
		_house(Vector3(4, 0, -9), 4, CREAM, false)
		_shed(Vector3(20, 0, -5), Vector3(9, 5, 12), OLIVE)
		_pole_sign(Vector3(17, 0, 4), "FEED", 6)
		_pylon(Vector3(-30, 0, 9))
	else:
		_house(Vector3(-5, 0, -13), 7, TEAL, false)
		_house(Vector3(12, 0, 4), 4.6, SAND, true)
		_container(Vector3(-15, 0, 7), -0.75, RED)
		_barrels(Vector3(7, 0, -15), 5)
	_low_wall(Vector3(-18, 0, 14), Vector3(-4, 0, 14), 1.1)
	_wreck(Vector3(1, 0, 6), 0.52)
	if _site.name == &"KilnRow":
		# The beehive kilns the place is named after.
		for i in 3:
			_kiln(Vector3(-26 + i * 11.0, 0, -24))
		_box(Vector3(9, 0.55, 11), Vector3(3.2, 1.1, 1.6), Color(0.72, 0.36, 0.25, 0.0))
		_box(Vector3(12.6, 0.4, 12), Vector3(2.4, 0.8, 1.6), Color(0.66, 0.32, 0.22, 0.0), true, 0.4)
	else:
		# Raked salt, the reason anyone lived here.
		for heap: Vector3 in [Vector3(-22, 0, -8), Vector3(-27, 0, 0), Vector3(-20, 0, 1), Vector3(24, 0, -10)]:
			IslandMeshes.add_cone(_st, heap, _rng.randf_range(3.0, 4.6), _rng.randf_range(2.2, 3.4), 9, SALT, SALT)
			_collide(heap + Vector3.UP * 0.9, Vector3(4, 1.8, 4))
		_windpump(Vector3(19, 0, -18))
	_low_wall(Vector3(6, 0, 15), Vector3(16, 0, 15), 1.2)
	_lamp_post(Vector3(-9, 0, 9), 0.0)
	_lamp_post(Vector3(12, 0, 11), PI)


func _fuel() -> void:
	_house(Vector3(0, 0, -11), 6, CREAM, true)
	_box(Vector3(0, 5.34, 5), Vector3(18, 0.46, 9), RED)
	_box(Vector3(0, 5.05, 5), Vector3(17.8, 0.18, 8.8), CREAM, false)
	for x in [-5, 5]:
		_box(Vector3(x, 2.5, 5), Vector3(0.4, 5, 0.4), TEAL)
		_box(Vector3(x, 0.14, 5), Vector3(1.7, 0.28, 6), CONCRETE)
		for z in [3, 7]:
			_box(Vector3(x, 1.18, z), Vector3(0.98, 1.8, 0.58), RED)
			_box(Vector3(x, 1.8, z), Vector3(1.1, 0.79, 0.64), CREAM, false)
			_box(Vector3(x, 1.87, z + 0.34), Vector3(0.86, 0.35, 0.07), JunkyardMeshes.GLASS, false)
			var last := Vector3(x + 0.54, 1.9, z)
			for next: Vector3 in [Vector3(x+0.9, 1.1, z), Vector3(x+0.82, 0.5, z), Vector3(x+0.52, 1.3, z)]:
				JunkyardMeshes.rod(_st, last, next, 0.045, JunkyardMeshes.RUBBER)
				last = next
	_pole_sign(Vector3(12, 0, 11), "GAS", 8)
	_barrels(Vector3(-9, 0, -6), 3)
	_wreck(Vector3(-13, 0, 3), -0.4)
	_lamp_post(Vector3(13, 0, -4), PI)
	_neon(Vector3(0, 5.3, 9.55), Vector3(17.6, 0.14, 0.12), LAMP)
	for x: float in [-9.0, 9.0]:
		_planter(Vector3(x, 0, 13), 0.0)
	_crates(Vector3(8, 0, -9), 3)


func _pylon(at: Vector3) -> void:
	for i in 4:
		var a := Vector3(1 if i < 2 else -1, 0, 1 if i in [1, 2] else -1)
		var b := a.rotated(Vector3.UP, PI * 0.5)
		for j in 6:
			var bottom := at + Vector3.UP * j * 4
			var r := 3 - j * 0.4
			JunkyardMeshes.rod(_st, bottom + a*r, bottom + Vector3.UP*4 + a*(r-0.4), 0.16, JunkyardMeshes.IRON, 4)
			JunkyardMeshes.rod(_st, bottom + a*r, bottom + Vector3.UP*4 + b*(r-0.4), 0.1, JunkyardMeshes.IRON, 4)
			JunkyardMeshes.rod(_st, bottom + a*r, bottom + b*r, 0.1, JunkyardMeshes.IRON, 4)
		_collide(at + a * 2.8 + Vector3.UP*2, Vector3(0.5, 4, 0.5))
	for y in [18, 22]:
		_box(at + Vector3.UP*y, Vector3(12, 0.3, 0.6), JunkyardMeshes.IRON, false)
		for side in [-1, 1]:
			var end := at + Vector3(5.7*side, y, 0)
			JunkyardMeshes.rod(_st, end, at + Vector3.UP*(y+2), 0.12, JunkyardMeshes.IRON)
			JunkyardMeshes.rod(_st, end, end + Vector3.DOWN, 0.2, TEAL)


func _siding() -> void:
	# A broken freight spur alongside the mill loading dock.
	for i in range(-38, 42):
		if i not in [-33, -29, 21, 33]:
			_box(Vector3(33, 0.06, i), Vector3(2.9, 0.12, 0.28), JunkyardMeshes.WOOD, false)
	for side: int in [-1, 1]:
		_box(Vector3(33 + side * 0.85, 0.2, 1.5), Vector3(0.13, 0.18, 79), JunkyardMeshes.IRON, false)
	_box(Vector3(28, 0.64, -7), Vector3(5, 1.28, 23), CONCRETE)
	for z in [-15, -3]:
		var car := Vector3(33, 0, z)
		_box(car + Vector3.UP * 1.21, Vector3(3.2, 0.3, 10.8), JunkyardMeshes.IRON, false)
		_collide(car + Vector3.UP * 0.68, Vector3(3, 1.36, 10.8))
		for s: int in [-1, 1]:
			for offset in [-0.73, 0.73]:
				var axle := car + Vector3(0, 0.68, 3.5 * s + offset)
				JunkyardMeshes.rod(_st, axle + Vector3.LEFT, axle + Vector3.RIGHT, 0.12, JunkyardMeshes.IRON)
				for x in [-1, 1]:
					JunkyardMeshes.rod(_st, axle + Vector3.RIGHT * x * 0.74, axle + Vector3.RIGHT * x, 0.42, JunkyardMeshes.DARK, 10)
		if z == -15:
			_container(car + Vector3.UP * 1.36, PI / 2, RED)
		else:
			for i in 3:
				JunkyardMeshes.rod(_st, car + Vector3(i - 1, 1.84, -4), car + Vector3(i - 1, 1.84, 4), 0.47, JunkyardMeshes.IRON, 10)
			_collide(car + Vector3.UP * 1.8, Vector3(3, 0.9, 8))
	for x in [32, 34]:
		JunkyardMeshes.rod(_st, Vector3(x, 0, -38), Vector3(x, 1.2, -36), 0.18, JunkyardMeshes.IRON, 4)
	_box(Vector3(33, 1.15, -36), Vector3(3.4, 0.38, 0.45), RED)


func _mill() -> void:
	_siding()
	_pylon(Vector3(-22, 0, 12))
	_house(Vector3(-13, 0, -6), 4.5, SAND, true)
	_shed(Vector3(7, 0, -11), Vector3(18, 8, 15), KHAKI)
	for i in 6:
		_box(Vector3(-1 + 3*i, 6, -3.4), Vector3(2.5, 2, 0.18), JunkyardMeshes.GLASS, false)
		_box(Vector3(-1 + 3*i, 6, -3.26), Vector3(0.12, 2, 0.15), CONCRETE, false)
		_box(Vector3(-2.5 + 3*i, 4, -3.18), Vector3(0.35, 8, 0.55), JunkyardMeshes.IRON)
	for i in 2:
		var base := Vector3(3 + 8*i, 0, -24)
		IslandMeshes.add_prism(_st, base, base + Vector3.UP * 28, 2.5, 1.25, 12, ROCK, JunkyardMeshes.IRON)
		_collide(base + Vector3.UP*7, Vector3(4, 14, 4))
		for y in [19, 23, 27]:
			JunkyardMeshes.rod(_st, base + Vector3.UP*y, base + Vector3.UP*(y+1), 2.66 - y * 0.045, CREAM, 12)
		var tank := Vector3(21, 0, -5 - 8*i)
		JunkyardMeshes.rod(_st, tank, tank + Vector3.UP*10, 3.2, CONCRETE, 12)
		_collide(tank + Vector3.UP*5, Vector3(5.5, 10, 5.5))
		for y in [2, 8]:
			JunkyardMeshes.rod(_st, tank + Vector3.UP*y, tank + Vector3.UP*(y+0.3), 3.3, RED, 12)
			JunkyardMeshes.rod(_st, tank + Vector3.UP*y, tank + Vector3(-6, y, 0), 0.35, JunkyardMeshes.IRON)
	_container(Vector3(10, 0, 9), -0.15, TEAL)
	_wreck(Vector3(-7, 0, 8), 0.6)
	_low_wall(Vector3(-20, 0, 18), Vector3(-6, 0, 20), 1.3)
	_box(Vector3(2, 0.7, 14), Vector3(3.2, 1.4, 1.2), CONCRETE, true, 0.3)
	_lamp_post(Vector3(-4, 0, 3), 0.0)
	_lamp_post(Vector3(18, 0, 5), PI)


func _ship() -> void:
	# Battered ferry with flared bow, raised wheelhouse and a broken mast.
	var sections := [Vector3(-19, 2, 3), Vector3(-14, 5, 4.6), Vector3(8, 5, 4.6),
		Vector3(14, 5.5, 3.5), Vector3(21, 7, 0)]
	var hull := IslandMeshes.begin()
	for i in sections.size() - 1:
		var a: Vector3 = sections[i]
		var b: Vector3 = sections[i+1]
		for s: int in [-1, 1]:
			var p := Vector3(a.x, a.y, a.z*s)
			var q := Vector3(b.x, b.y, b.z*s)
			var u := Vector3(a.x * 0.88, -0.4, a.z*s*0.52)
			var v := Vector3(b.x * 0.88, -0.4, b.z*s*0.52)
			_face(hull, p, q, v, u, TEAL, Vector3.BACK*s)
			JunkyardMeshes.rod(_st, p, q, 0.27, CREAM)
			JunkyardMeshes.rod(_st, p.lerp(u, 0.23), q.lerp(v, 0.23), 0.13, RED)
		_face(hull, a, b, Vector3(b.x,b.y,-b.z), Vector3(a.x,a.y,-a.z), JunkyardMeshes.WOOD, Vector3.UP)
	_face(hull, sections[0], Vector3(-19,2,-3), Vector3(-16.72,-0.4,-1.56), Vector3(-16.72,-0.4,1.56), TEAL, Vector3.LEFT)
	var body := MeshInstance3D.new()
	body.mesh = hull.commit()
	body.material_override = _material
	_site.add_child(body)
	IslandCollision.add_trimesh(_site, "Hull", body.mesh.get_faces())
	_box(Vector3(-5, 7, 0), Vector3(11, 4, 7), CREAM)
	_box(Vector3(-5, 9.2, 0), Vector3(12, 0.42, 8), TEAL)
	for side in [-1, 1]:
		for i in 5:
			_box(Vector3(-9 + i*2, 7.8, side*3.54), Vector3(1.6, 1.36, 0.15), JunkyardMeshes.GLASS, false)
		for i in 9:
			JunkyardMeshes.rod(_st, Vector3(-13+2.5*i, 5, side*4.5), Vector3(-13+2.5*i, 6, side*4.5), 0.06, JunkyardMeshes.IRON)
		JunkyardMeshes.rod(_st, Vector3(-13, 6, side*4.5), Vector3(7, 6, side*4.5), 0.07, JunkyardMeshes.IRON)
	JunkyardMeshes.rod(_st, Vector3(-6, 9, 0), Vector3(-6, 13, 0), 1.2, RED, 10)
	JunkyardMeshes.rod(_st, Vector3(5, 5, 0), Vector3(3, 17, 0), 0.26, JunkyardMeshes.IRON)
	JunkyardMeshes.rod(_st, Vector3(3.5, 14, -4), Vector3(3.5, 14, 4), 0.16, JunkyardMeshes.IRON)
	_crates(Vector3(3, 5, 1), 3)
	# What she lost when the lake dried up under her.
	JunkyardMeshes.rod(_st, Vector3(22, 0.4, 8), Vector3(22, 3.2, 8.6), 0.22, JunkyardMeshes.IRON, 6)
	JunkyardMeshes.rod(_st, Vector3(20.4, 0.5, 8), Vector3(23.6, 0.5, 8), 0.24, JunkyardMeshes.IRON, 6)
	_collide(Vector3(22, 1.4, 8.2), Vector3(3.2, 2.8, 0.8))
	_container(Vector3(-9, 0, 12), 0.5, RED)
	_container(Vector3(9, 0, -11), -0.35, KHAKI)
	_barrels(Vector3(2, 0, 10), 5)
	_crates(Vector3(-15, 0, -9), 4)
	_lamp_post(Vector3(12, 0, 9), PI)
	_wreck(Vector3(-22, 0, 13), 0.8)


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
	# A tilted dish on the hut side, blast walls and red beacons on the mast.
	var dish := Vector3(14, 3.2, -10)
	JunkyardMeshes.rod(_st, Vector3(14, 0, -10), dish, 0.35, JunkyardMeshes.IRON, 8)
	_collide(Vector3(14, 1.6, -10), Vector3(0.8, 3.2, 0.8))
	IslandMeshes.add_prism(_st, dish, dish + Vector3(0.4, 1.1, 1.3), 0.5, 3.0, 14, WHITE, CREAM)
	JunkyardMeshes.rod(_st, dish + Vector3(0.4, 1.0, 1.2), dish + Vector3(1.0, 2.5, 3.0), 0.08, JunkyardMeshes.IRON)
	for y: float in [16.0, 33.4]:
		_neon(Vector3(-6, y, -10), Vector3(0.7, 0.5, 0.7), Color(1.0, 0.25, 0.15))
	_sandbags(Vector3(-3, 0, 12), Vector3(4, 0, 13))
	_low_wall(Vector3(-20, 0, -8), Vector3(-20, 0, 6), 1.3)
	_lamp_post(Vector3(3, 0, -5), 0.0)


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
	# Tank traps on the approach, a floodlit yard and a burnt-out second car.
	for x: float in [-15.0, -11.0, 13.0, 17.0]:
		_hedgehog(Vector3(x, 0, 17 + absf(x) * 0.1))
	_box(Vector3(-16, 7.7, 6.4), Vector3(0.9, 0.6, 0.5), JunkyardMeshes.IRON, false)
	_neon(Vector3(-16, 7.7, 6.7), Vector3(0.7, 0.45, 0.08), LAMP)
	_tent(Vector3(14, 0, -5), OLIVE)
	_lamp_post(Vector3(5, 0, 1), PI)
	_lamp_post(Vector3(-13, 0, -8), 0.0)
	_wreck(Vector3(15, 0, 10), 0.4)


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
	# The flare stack that never went out, a pipe rack to crouch behind.
	JunkyardMeshes.rod(_st, Vector3(18, 0, -10), Vector3(18, 15, -10), 0.3, JunkyardMeshes.IRON, 8)
	_collide(Vector3(18, 3, -10), Vector3(0.8, 6, 0.8))
	IslandMeshes.add_cone(_glow_tool(), Vector3(18, 15, -10), 0.8, 3.2, 7, Color(1.0, 0.5, 0.12), Color(1.0, 0.86, 0.35))
	_light(Vector3(18, 16.5, -10), 22.0, 4.0)
	for i in 5:
		JunkyardMeshes.rod(_st, Vector3(-13, 0.35 + (i / 3) * 0.6, 9 + (i % 3) * 0.75), Vector3(-5, 0.35 + (i / 3) * 0.6, 9 + (i % 3) * 0.75), 0.33, RUST if i % 2 else JunkyardMeshes.IRON, 8)
	_collide(Vector3(-9, 0.6, 9.75), Vector3(8, 1.2, 2.2))
	_sandbags(Vector3(5, 0, 11), Vector3(12, 0, 10))
	_lamp_post(Vector3(-15, 0, -12), 0.0)
	_lamp_post(Vector3(10, 0, 0), PI)


func _homestead() -> void:
	# The surveyor's house with its wind pump, water tank and a fenced yard.
	_house(Vector3(0, 0, -9), 5, KHAKI, true)
	_windpump(Vector3(-13, 0, -8))
	IslandMeshes.add_prism(_st, Vector3(-9, 0, -14), Vector3(-9, 2.6, -14), 1.8, 1.8, 12, TEAL, JunkyardMeshes.IRON)
	_collide(Vector3(-9, 1.3, -14), Vector3(3.2, 2.6, 3.2))
	_low_wall(Vector3(-14, 0, 9), Vector3(-3, 0, 11), 1.1)
	_low_wall(Vector3(5, 0, 11), Vector3(14, 0, 8), 1.1)
	_barrels(Vector3(8, 0, -6), 3)
	_crates(Vector3(11, 0, 1), 3)
	_lamp_post(Vector3(4, 0, 6), PI)
	_wreck(Vector3(-9, 0, 3), 0.7)


func _pileup() -> void:
	# A freight truck folded across the shoulder and everything that ran into it.
	_wreck(Vector3(-42, 0, -5), 0.24)
	_wreck(Vector3(-40, 0, 0), 1.33)
	_wreck(Vector3(-41, 0, 5), -0.5)
	_truck(Vector3(-20, 0, 8), 0.9, RED, 2.2, OLIVE)
	_container(Vector3(-4, 0, -4), 1.24, TEAL)
	_container(Vector3(4, 0, 7), -0.3, KHAKI)
	_barrels(Vector3(-8, 0, 9), 6)
	_crates(Vector3(9, 0, -3), 4)
	_wreck(Vector3(-10, 0, 17), 2.4)
	for x: float in [-28.0, -14.0, 0.0]:
		_box(Vector3(x, 0.45, 22), Vector3(3.0, 0.9, 0.6), CONCRETE, true, _rng.randf_range(-0.3, 0.3))
	_lamp_post(Vector3(12, 0, 12), PI)


func _airstrip() -> void:
	# A dirt strip with a cargo plane that never took off, a hangar and a tower.
	_box(Vector3(0, 0.05, 20), Vector3(122, 0.1, 13), Color(0.36, 0.33, 0.32, 0.0), false)
	for i in 10:
		_box(Vector3(-54 + i * 12, 0.11, 20), Vector3(5, 0.03, 0.5), CREAM, false)
	for x: float in [-59.0, 59.0]:
		for i in 4:
			_box(Vector3(x, 0.11, 15.5 + i * 3), Vector3(4, 0.03, 1.1), CREAM, false)
	_hangar(Vector3(-30, 0, -16), 11.0, 22.0, TEAL)
	_plane(Vector3(26, 0, -6), 0.42)
	# Control tower.
	_box(Vector3(2, 4, -18), Vector3(4.4, 8, 4.4), CREAM)
	_box(Vector3(2, 9.3, -18), Vector3(6, 2.6, 6), JunkyardMeshes.GLASS)
	_box(Vector3(2, 10.8, -18), Vector3(6.8, 0.4, 6.8), RED, false)
	_box(Vector3(2, 7.9, -18), Vector3(6.6, 0.3, 6.6), RED, false)
	_box(Vector3(2, 1.1, -15.75), Vector3(1.1, 2.2, 0.1), JunkyardMeshes.DARK, false)
	_label("Name", "BROKEN ARROW", Vector3(2, 6.2, -15.77), 0.0, 64, 0.011)
	_neon(Vector3(2, 11.6, -18), Vector3(0.5, 0.5, 0.5), Color(1.0, 0.25, 0.15))
	# Windsock.
	JunkyardMeshes.rod(_st, Vector3(-12, 0, 11), Vector3(-12, 6, 11), 0.1, WHITE)
	IslandMeshes.add_prism(_st, Vector3(-12, 5.8, 11), Vector3(-9, 5.2, 11.8), 0.55, 0.25, 8, RED, WHITE)
	_sandbags(Vector3(-9, 0, -2), Vector3(-2, 0, -4))
	_sandbags(Vector3(8, 0, 5), Vector3(14, 0, 8))
	_container(Vector3(12, 0, -22), 0.2, OLIVE)
	_crates(Vector3(8, 0, -13), 5)
	_barrels(Vector3(-15, 0, -3), 6)
	_lamp_post(Vector3(-16, 0, -8), 0.0)
	_lamp_post(Vector3(9, 0, -6), PI)
	_wreck(Vector3(-7, 0, 7), 1.4)
	_wreck(Vector3(40, 0, 8), -0.6)


func _truck_stop() -> void:
	# High diesel canopy, parked freight trucks and a sign seen from a mile away.
	_box(Vector3(-13, 2.4, -18), Vector3(20, 4.8, 10), CREAM)
	_box(Vector3(-13, 4.95, -18), Vector3(20.8, 0.5, 10.8), TEAL, false)
	for i in 4:
		_box(Vector3(-20 + i * 4.2, 2.0, -12.95), Vector3(3.2, 2.0, 0.12), JunkyardMeshes.GLASS, false)
	_box(Vector3(-4.6, 1.25, -12.95), Vector3(1.5, 2.5, 0.12), JunkyardMeshes.DARK, false)
	_label("Name", "DUSTLINE TRUCK STOP", Vector3(-13, 4.1, -12.9), 0.0, 72, 0.014)
	_box(Vector3(12, 7.2, -8), Vector3(22, 0.9, 11), TEAL)
	_box(Vector3(12, 6.65, -8), Vector3(21.6, 0.2, 10.6), CREAM, false)
	for x: float in [4.0, 12.0, 20.0]:
		_box(Vector3(x, 3.4, -8), Vector3(0.55, 6.8, 0.55), CREAM)
		_box(Vector3(x, 0.16, -8), Vector3(1.6, 0.32, 7), CONCRETE)
		for z: float in [-10.0, -6.0]:
			_box(Vector3(x, 1.25, z), Vector3(1.0, 1.9, 0.6), RED)
			_box(Vector3(x, 1.7, z + 0.33), Vector3(0.7, 0.4, 0.06), JunkyardMeshes.GLASS, false)
		_neon(Vector3(x, 6.5, -8), Vector3(1.6, 0.08, 0.5), LAMP)
	_light(Vector3(12, 5.6, -8), 17.0, 3.0)
	_truck(Vector3(-26, 0, 8), 0.05, RED, 0.05, WHITE)
	_truck(Vector3(-17, 0, 12), 0.12, TEAL, 0.3, KHAKI)
	JunkyardMeshes.rod(_st, Vector3(27, 0, 20), Vector3(27, 17, 20), 0.4, JunkyardMeshes.IRON, 8)
	_collide(Vector3(27, 3, 20), Vector3(0.9, 6, 0.9))
	_box(Vector3(27, 18, 20), Vector3(9, 3.6, 0.5), RED, false)
	_label("PoleSign", "TRUCKS", Vector3(27, 18, 20.27), 0.0, 160, 0.026)
	_label("PoleSignBack", "TRUCKS", Vector3(27, 18, 19.73), PI, 160, 0.026)
	_neon(Vector3(27, 20.0, 20), Vector3(9.2, 0.16, 0.6), LAMP)
	for x: float in [-6.0, 2.0, 10.0]:
		_box(Vector3(x, 0.45, 16), Vector3(3.0, 0.9, 0.6), CONCRETE)
	_barrels(Vector3(-1, 0, -13), 4)
	_crates(Vector3(26, 0, -4), 4)
	_container(Vector3(25, 0, -19), 0.0, KHAKI)
	_lamp_post(Vector3(-9, 0, 2), 0.0)
	_wreck(Vector3(5, 0, 5), 0.6)
	_wreck(Vector3(18, 0, 8), 2.0)


func _solar_farm() -> void:
	# Tilted panels in rows: long low cover, half of it smashed.
	for row in 4:
		var z := -26.0 + row * 9.0
		for i in 7:
			var at := Vector3(-33 + i * 10.5, 0, z)
			if (row >= 2 and i in [3, 4]) or _rng.randf() < 0.08:
				continue
			_panel(at, _rng.randf() < 0.22)
	_shed(Vector3(-2, 0, 0), Vector3(6, 3.2, 4), CREAM)
	_box(Vector3(9, 1.0, -1), Vector3(2.4, 2.0, 1.8), OLIVE)
	_box(Vector3(12.5, 1.0, -1), Vector3(2.4, 2.0, 1.8), OLIVE)
	for x: float in [8.4, 9.6, 11.9, 13.1]:
		JunkyardMeshes.rod(_st, Vector3(x, 2, -1), Vector3(x, 2.8, -1), 0.14, TEAL, 6)
	_pylon(Vector3(27, 0, 15))
	_sign_board(Vector3(-2, 4.6, 1.2), Vector3(7, 1.3, 0.2), "SUNFALL", RED)
	_low_wall(Vector3(-22, 0, 17), Vector3(-10, 0, 17), 1.1)
	_barrels(Vector3(-8, 0, 4), 3)
	_crates(Vector3(4, 0, 7), 4)
	_container(Vector3(-16, 0, 10), 0.3, WHITE)
	_lamp_post(Vector3(3, 0, 12), PI)
	_wreck(Vector3(-4, 0, 13), 1.0)
	_wreck(Vector3(15, 0, 9), -0.5)


func _drive_in() -> void:
	# The last picture show: the screen stands, the audience never left.
	for x: float in [-11.0, -3.7, 3.7, 11.0]:
		_box(Vector3(x, 6, -29.4), Vector3(0.6, 12, 0.6), JunkyardMeshes.IRON)
		JunkyardMeshes.rod(_st, Vector3(x, 9, -29.6), Vector3(x, 0, -34), 0.18, JunkyardMeshes.IRON, 5)
	for i in 6:
		for j in 3:
			if (i == 4 and j == 2) or (i == 1 and j == 0):
				continue
			_box(Vector3(-10 + i * 4, 4.6 + j * 3.4, -29), Vector3(3.96, 3.36, 0.24), WHITE.darkened(0.03 * ((i + j) % 2)), j == 0)
	_box(Vector3(0, 1.4, -29), Vector3(24, 2.8, 0.3), RED)
	_label("Name", "STARLITE", Vector3(0, 1.4, -28.8), 0.0, 150, 0.018)
	_box(Vector3(0, 1.6, -1), Vector3(6, 3.2, 5), CREAM)
	_box(Vector3(0, 3.35, -1), Vector3(6.8, 0.3, 5.8), TEAL, false)
	_box(Vector3(0, 2.3, -3.55), Vector3(1.2, 0.6, 0.1), JunkyardMeshes.DARK, false)
	_box(Vector3(0, 1.9, 1.56), Vector3(3.6, 1.2, 0.12), JunkyardMeshes.GLASS, false)
	_label("Snacks", "SNACKS", Vector3(0, 2.85, 1.6), 0.0, 60, 0.012)
	for row in 2:
		for i in 7:
			var x := -24.0 + i * 8.0
			var z := -18.0 + row * 9.0
			if absf(x) < 5.0 and row == 1:
				continue
			JunkyardMeshes.rod(_st, Vector3(x, 0, z), Vector3(x, 1.3, z), 0.07, JunkyardMeshes.IRON)
			_box(Vector3(x, 1.35, z), Vector3(0.5, 0.35, 0.3), CREAM, false)
			_box(Vector3(x, 0.14, z + 1.8), Vector3(6.4, 0.28, 0.8), SPOIL, false)
	for at: Vector3 in [Vector3(-20, 0, -14), Vector3(-4, 0, -15), Vector3(12, 0, -14.5), Vector3(20, 0, -5)]:
		_wreck(at, PI + _rng.randf_range(-0.2, 0.2))
	_pole_sign(Vector3(17, 0, 23), "STARLITE", 9.0)
	_neon(Vector3(17, 10.0, 23), Vector3(4.2, 0.14, 0.36), TEAL)
	_low_wall(Vector3(-22, 0, 14), Vector3(-9, 0, 14), 1.2)
	_low_wall(Vector3(6, 0, 13), Vector3(14, 0, 13), 1.2)
	_barrels(Vector3(5, 0, 1), 3)
	_lamp_post(Vector3(-8, 0, 4), 0.0)
	_lamp_post(Vector3(12, 0, 6), PI)


func _mission() -> void:
	# An adobe church with an open nave, a bell tower and a walled graveyard.
	var wall := 0.7
	_box(Vector3(0, 0.05, -11), Vector3(12.6, 0.1, 19), CONCRETE, false)
	for side: int in [-1, 1]:
		_box(Vector3(side * 6, 1.0, -11), Vector3(wall, 2.0, 18), ADOBE)
		for i in 5:
			_box(Vector3(side * 6, 3.4, -19.2 + i * 4.1), Vector3(wall, 2.8, 2.1), ADOBE)
		_box(Vector3(side * 6, 5.2, -11), Vector3(wall, 0.9, 18), ADOBE)
		_box(Vector3(side * 6.7, 1.4, -8), Vector3(1.0, 2.8, 1.2), ADOBE.darkened(0.06))
		_box(Vector3(side * 6.7, 1.4, -15), Vector3(1.0, 2.8, 1.2), ADOBE.darkened(0.06))
		_box(Vector3(side * 3.9, 2.8, -2), Vector3(4.8, 5.6, wall), ADOBE)
	_box(Vector3(0, 2.8, -20), Vector3(12.6, 5.6, wall), ADOBE)
	_box(Vector3(0, 4.6, -2), Vector3(3.2, 2.0, wall), ADOBE)
	for i in 5:
		if i != 2:
			JunkyardMeshes.rod(_st, Vector3(-6.6, 5.75, -18 + i * 3.8), Vector3(6.6, 5.75, -18 + i * 3.8), 0.17, JunkyardMeshes.WOOD, 5)
	# Stepped gable and a cross.
	for i in 3:
		_box(Vector3(0, 6.0 + i * 0.9, -2), Vector3(9 - i * 2.8, 0.9, wall), ADOBE, false)
	_box(Vector3(0, 9.6, -2), Vector3(0.22, 2.2, 0.22), JunkyardMeshes.WOOD, false)
	_box(Vector3(0, 9.9, -2), Vector3(1.3, 0.22, 0.22), JunkyardMeshes.WOOD, false)
	# Bell tower.
	_box(Vector3(9.2, 4, -4), Vector3(4, 8, 4), ADOBE.darkened(0.04))
	for x: float in [7.6, 10.8]:
		for z: float in [-5.6, -2.4]:
			_box(Vector3(x, 9.4, z), Vector3(0.8, 2.8, 0.8), ADOBE)
	_box(Vector3(9.2, 11, -4), Vector3(4.4, 0.5, 4.4), Color(0.7, 0.34, 0.24, 0.0))
	IslandMeshes.add_cone(_st, Vector3(9.2, 11.2, -4), 2.4, 1.8, 8, Color(0.7, 0.34, 0.24, 0.0), Color(0.6, 0.28, 0.2, 0.0))
	IslandMeshes.add_prism(_st, Vector3(9.2, 8.9, -4), Vector3(9.2, 10.2, -4), 0.8, 0.35, 10, JunkyardMeshes.HAZARD, JunkyardMeshes.IRON)
	for i in 3:
		_box(Vector3(-3, 0.45, -8 - i * 3), Vector3(3.6, 0.9, 0.7), JunkyardMeshes.WOOD, true, _rng.randf_range(-0.2, 0.2))
	# Graveyard behind a broken wall, and a well.
	_low_wall(Vector3(-22, 0, -14), Vector3(-10, 0, -14), 1.3)
	_low_wall(Vector3(-22, 0, -14), Vector3(-22, 0, 4), 1.3)
	for i in 8:
		var grave := Vector3(-19.5 + (i % 4) * 2.8, 0, -10 + (i / 4) * 4.5)
		_box(grave + Vector3.UP * 0.55, Vector3(0.16, 1.1, 0.16), WHITE, false, 0.1 * (i % 3))
		_box(grave + Vector3.UP * 0.8, Vector3(0.7, 0.16, 0.16), WHITE, false, 0.1 * (i % 3))
	IslandMeshes.add_prism(_st, Vector3(-7, 0, 9), Vector3(-7, 1.0, 9), 1.3, 1.2, 10, ROCK, JunkyardMeshes.DARK)
	_collide(Vector3(-7, 0.5, 9), Vector3(2.2, 1.0, 2.2))
	for x: float in [-8.1, -5.9]:
		JunkyardMeshes.rod(_st, Vector3(x, 0.8, 9), Vector3(x, 2.8, 9), 0.1, JunkyardMeshes.WOOD, 4)
	_box(Vector3(-7, 2.9, 9), Vector3(3, 0.15, 1.8), Color(0.7, 0.34, 0.24, 0.0), false)
	_label("Name", "SANTA ROSA", Vector3(0, 4.7, -1.6), 0.0, 72, 0.012)
	_low_wall(Vector3(5, 0, 12), Vector3(17, 0, 10), 1.3)
	_crates(Vector3(12, 0, 2), 3)
	_lamp_post(Vector3(4, 0, 6), PI)
	_wreck(Vector3(10, 0, 17), 0.5)
	_wreck(Vector3(-15, 0, 12), 1.8)


## Cover, a lamp and a wreck around the ruins of the old highway.
func _ruin_yard(kind: String) -> void:
	match kind:
		"gas_ruin":
			_barrels(Vector3(-11, 0, -10), 4)
			_container(Vector3(15, 0, -12), 0.4, TEAL)
			_lamp_post(Vector3(12, 0, 10), PI)
			_wreck(Vector3(-15, 0, 7), 0.5)
		"shed_ruin":
			_crates(Vector3(7, 0, -3), 3)
			_low_wall(Vector3(-13, 0, 3), Vector3(-7, 0, 5), 1.2)
			_lamp_post(Vector3(6, 0, 4), PI)
			_wreck(Vector3(12, 0, 3), 1.2)
		"sealed_tunnel":
			_container(Vector3(-17, 0, 24), 0.3, OLIVE)
			_barrels(Vector3(15, 0, 22), 4)
			_sandbags(Vector3(11, 0, 28), Vector3(17, 0, 30))
			_wreck(Vector3(16, 0, 38), 0.4)
		"cliff_end":
			_barrels(Vector3(11, 0, 12), 3)
			_lamp_post(Vector3(-10, 0, 10), PI * 0.5)


# --- set pieces ---------------------------------------------------------------------

## `offset` in the space of something at `base` turned by `yaw`.
func _turn(base: Vector3, yaw: float, offset: Vector3) -> Vector3:
	return base + Basis(Vector3.UP, yaw) * offset


func _glow_tool() -> SurfaceTool:
	if _glow == null:
		_glow = IslandMeshes.begin()
	return _glow


## An unlit bright box: tubes, lenses and beacons.
func _neon(center: Vector3, size: Vector3, color: Color) -> void:
	JunkyardMeshes.box(_glow_tool(), center, size, Color(color.lightened(0.15), 1.0))


func _light(at: Vector3, reach: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = LAMP
	light.light_energy = energy
	light.omni_range = reach
	light.distance_fade_enabled = true
	light.distance_fade_begin = 120.0
	light.distance_fade_length = 30.0
	_site.add_child(light)


## A yard lamp: a steel mast with an arm towards `yaw` (0 = site +X).
func _lamp_post(at: Vector3, yaw: float) -> void:
	JunkyardMeshes.rod(_st, at, at + Vector3.UP * 5.4, 0.11, JunkyardMeshes.IRON, 6)
	_box(at + Vector3.UP * 0.25, Vector3(0.6, 0.5, 0.6), CONCRETE, false)
	var head := _turn(at, yaw, Vector3(1.5, 5.4, 0))
	JunkyardMeshes.rod(_st, at + Vector3.UP * 5.3, head + Vector3.UP * 0.1, 0.07, JunkyardMeshes.IRON, 5)
	JunkyardMeshes.box(_st, head, Vector3(0.9, 0.2, 0.5), JunkyardMeshes.IRON, yaw)
	JunkyardMeshes.box(_glow_tool(), head + Vector3.DOWN * 0.13, Vector3(0.74, 0.08, 0.38), LAMP, yaw)
	_collide(at + Vector3.UP * 2.7, Vector3(0.26, 5.4, 0.26))
	_light(head + Vector3.DOWN * 0.5, 13.0, 2.2)


func _picnic_table(at: Vector3, yaw: float) -> void:
	_box(at + Vector3.UP * 0.78, Vector3(2.2, 0.1, 0.9), JunkyardMeshes.WOOD, false, yaw)
	for side: int in [-1, 1]:
		_box(_turn(at, yaw, Vector3(0, 0.45, side * 0.8)), Vector3(2.2, 0.08, 0.3), JunkyardMeshes.WOOD, false, yaw)
		_box(_turn(at, yaw, Vector3(side * 0.8, 0.38, 0)), Vector3(0.1, 0.76, 1.5), JunkyardMeshes.IRON, false, yaw)
	_collide(at + Vector3.UP * 0.42, Vector3(2.2, 0.84, 1.8), yaw)


## A waist-high concrete planter with dead stalks.
func _planter(at: Vector3, yaw: float) -> void:
	_box(at + Vector3.UP * 0.5, Vector3(3.4, 1.0, 0.9), CONCRETE, true, yaw)
	for i in 5:
		var foot := _turn(at, yaw, Vector3(-1.3 + i * 0.65, 1.0, 0))
		JunkyardMeshes.rod(_st, foot, foot + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0.4, 0.9), _rng.randf_range(-0.2, 0.2)), 0.03, JunkyardMeshes.WOOD, 3)


## A steel tank trap.
func _hedgehog(at: Vector3) -> void:
	var c := at + Vector3.UP * 0.75
	for d: Vector3 in [Vector3(1, 0.75, 0.3), Vector3(-0.8, 0.75, 0.7), Vector3(0.1, 0.75, -1.0)]:
		JunkyardMeshes.rod(_st, c - d, c + d, 0.12, RUST, 4)
	_collide(c, Vector3(1.4, 1.5, 1.4))


## An army ridge tent, open at the front.
func _tent(at: Vector3, color: Color) -> void:
	for side: int in [-1, 1]:
		_face(_st, at + Vector3(side * 2.4, 0, -3), at + Vector3(side * 2.4, 0, 3), at + Vector3(0, 2.6, 3), at + Vector3(0, 2.6, -3), color, Vector3(side, 0.9, 0).normalized())
		_face(_st, at + Vector3(side * 2.35, 0, -3), at + Vector3(side * 2.35, 0, 3), at + Vector3(0, 2.55, 3), at + Vector3(0, 2.55, -3), color.darkened(0.3), Vector3(-side, -0.9, 0).normalized())
		JunkyardMeshes.rod(_st, at + Vector3(0, 0, side * 3), at + Vector3(0, 2.8, side * 3), 0.07, JunkyardMeshes.WOOD, 4)
	IslandMeshes._tri(_st, at + Vector3(-2.4, 0, -3), at + Vector3(2.4, 0, -3), at + Vector3(0, 2.6, -3), color.darkened(0.1), Vector3.FORWARD)
	_collide(at + Vector3.UP * 0.9, Vector3(3.6, 1.8, 6))


## A beehive kiln of red brick with a sooty mouth.
func _kiln(at: Vector3) -> void:
	var brick := Color(0.68, 0.33, 0.23, 0.0)
	IslandMeshes.add_prism(_st, at, at + Vector3.UP * 2.6, 4.2, 4.0, 12, brick, brick)
	IslandMeshes.add_prism(_st, at + Vector3.UP * 2.6, at + Vector3.UP * 4.6, 4.0, 2.4, 12, brick.lightened(0.06), brick)
	IslandMeshes.add_prism(_st, at + Vector3.UP * 4.6, at + Vector3.UP * 5.5, 2.4, 0.9, 12, brick.darkened(0.08), JunkyardMeshes.DARK)
	_box(at + Vector3(0, 1.1, 4.0), Vector3(2.2, 2.2, 0.8), brick.darkened(0.12), false)
	_box(at + Vector3(0, 0.95, 4.42), Vector3(1.4, 1.9, 0.06), JunkyardMeshes.DARK, false)
	for y: float in [0.9, 2.2]:
		JunkyardMeshes.rod(_st, at + Vector3.UP * y, at + Vector3.UP * (y + 0.14), 4.26, JunkyardMeshes.IRON, 12)
	_collide(at + Vector3.UP * 2.2, Vector3(6.6, 4.4, 6.6))
	_collide(at + Vector3.UP * 2.2, Vector3(6.2, 4.4, 6.2), PI * 0.25)


## A farm wind pump: lattice legs and a fan of blades.
func _windpump(at: Vector3) -> void:
	var hub := at + Vector3(0, 9.4, 0.7)
	for i in 4:
		var foot := Vector3(1.6, 0, 0).rotated(Vector3.UP, PI * 0.25 + i * PI * 0.5)
		var next := foot.rotated(Vector3.UP, PI * 0.5)
		JunkyardMeshes.rod(_st, at + foot, at + Vector3(foot.x * 0.12, 9.2, foot.z * 0.12), 0.09, JunkyardMeshes.WOOD, 4)
		for t: float in [0.25, 0.55]:
			var k := 1.0 - t * 0.88
			JunkyardMeshes.rod(_st, at + Vector3(foot.x * k, 9.2 * t, foot.z * k), at + Vector3(next.x * k, 9.2 * t, next.z * k), 0.05, JunkyardMeshes.WOOD, 4)
	for i in 10:
		if i == 3:
			continue
		var out := Vector3(cos(TAU * i / 10.0), sin(TAU * i / 10.0), 0)
		var side := out.cross(Vector3.BACK) * 0.36
		_face(_st, hub + out * 0.5 - side * 0.5, hub + out * 0.5 + side * 0.5, hub + out * 1.9 + side, hub + out * 1.9 - side, CREAM, Vector3.BACK)
		_face(_st, hub + out * 0.5 - side * 0.5, hub + out * 0.5 + side * 0.5, hub + out * 1.9 + side, hub + out * 1.9 - side, CREAM.darkened(0.2), Vector3.FORWARD)
	JunkyardMeshes.rod(_st, hub, hub + Vector3(0, 0, -2.6), 0.08, JunkyardMeshes.IRON, 5)
	_box(hub + Vector3(0, 0, -2.9), Vector3(0.06, 1.0, 1.2), RED, false)
	_collide(at + Vector3.UP * 1.5, Vector3(2.2, 3, 2.2))


## A freight truck facing local -Z at `yaw`, its trailer folded to `trailer_yaw`.
func _truck(at: Vector3, yaw: float, cab: Color, trailer_yaw: float, trailer: Color) -> void:
	var b := func(offset: Vector3, size: Vector3, color: Color, solid := true) -> void:
		_box(_turn(at, yaw, offset), size, color, solid, yaw)
	b.call(Vector3(0, 0.85, 0.6), Vector3(1.3, 0.35, 7.0), JunkyardMeshes.IRON)
	b.call(Vector3(0, 2.1, -0.9), Vector3(2.5, 2.5, 2.2), cab)
	b.call(Vector3(0, 1.45, -2.9), Vector3(1.9, 1.3, 1.9), cab.darkened(0.08))
	b.call(Vector3(0, 2.6, -2.03), Vector3(2.2, 0.95, 0.08), JunkyardMeshes.GLASS, false)
	b.call(Vector3(0, 3.5, -0.8), Vector3(2.4, 0.3, 1.8), cab.darkened(0.15), false)
	b.call(Vector3(0, 0.8, -3.95), Vector3(2.5, 0.45, 0.25), JunkyardMeshes.IRON, false)
	b.call(Vector3(0, 1.45, -3.88), Vector3(1.3, 0.9, 0.08), CREAM, false)
	for side: float in [-1.0, 1.0]:
		var stack := _turn(at, yaw, Vector3(side * 1.05, 1.6, 0.45))
		JunkyardMeshes.rod(_st, stack, stack + Vector3.UP * 2.8, 0.11, CREAM, 6)
		for z: float in [-2.8, 1.9, 3.2]:
			var hub := _turn(at, yaw, Vector3(side * 1.0, 0.52, z))
			var out := Basis(Vector3.UP, yaw) * Vector3(side * 0.24, 0, 0)
			JunkyardMeshes.rod(_st, hub - out, hub + out, 0.52, JunkyardMeshes.RUBBER, 10)
	var pin := _turn(at, yaw, Vector3(0, 0, 2.6))
	var t := func(offset: Vector3, size: Vector3, color: Color, solid := true) -> void:
		_box(_turn(pin, trailer_yaw, offset), size, color, solid, trailer_yaw)
	t.call(Vector3(0, 2.55, 4.9), Vector3(2.6, 2.7, 11.6), trailer)
	t.call(Vector3(0, 1.1, 4.9), Vector3(1.2, 0.25, 11.4), JunkyardMeshes.IRON, false)
	for i in 9:
		t.call(Vector3(0, 2.55, -0.3 + i * 1.3), Vector3(2.68, 2.5, 0.12), trailer.darkened(0.12), false)
	for side: float in [-1.0, 1.0]:
		for z: float in [8.0, 9.3]:
			var hub := _turn(pin, trailer_yaw, Vector3(side * 1.05, 0.52, z))
			var out := Basis(Vector3.UP, trailer_yaw) * Vector3(side * 0.24, 0, 0)
			JunkyardMeshes.rod(_st, hub - out, hub + out, 0.52, JunkyardMeshes.RUBBER, 10)


## A quarry dumper on wheels as tall as a man.
func _dumper(at: Vector3, yaw: float) -> void:
	var paint := Color(0.86, 0.62, 0.2, 0.55)
	_box(_turn(at, yaw, Vector3(0, 1.7, 0)), Vector3(2.8, 0.7, 8.4), JunkyardMeshes.IRON, true, yaw)
	_box(_turn(at, yaw, Vector3(-0.6, 3.1, -3.0)), Vector3(2.0, 2.1, 1.9), paint, true, yaw)
	_box(_turn(at, yaw, Vector3(-0.6, 3.4, -3.98)), Vector3(1.7, 1.0, 0.08), JunkyardMeshes.GLASS, false, yaw)
	_box(_turn(at, yaw, Vector3(0, 2.3, -3.9)), Vector3(3.6, 0.9, 0.8), paint.darkened(0.1), true, yaw)
	_box(_turn(at, yaw, Vector3(0, 3.0, 1.3)), Vector3(4.4, 0.35, 6.2), paint, true, yaw)
	for side: float in [-1.0, 1.0]:
		_box(_turn(at, yaw, Vector3(side * 2.1, 3.8, 1.3)), Vector3(0.25, 1.4, 6.2), paint, true, yaw)
		for z: float in [-2.7, 2.6]:
			var hub := _turn(at, yaw, Vector3(side * 1.75, 1.15, z))
			var out := Basis(Vector3.UP, yaw) * Vector3(side * 0.5, 0, 0)
			JunkyardMeshes.rod(_st, hub - out, hub + out, 1.15, JunkyardMeshes.RUBBER, 12)
			JunkyardMeshes.rod(_st, hub + out, hub + out * 1.05, 0.5, paint, 8)
			_collide(hub, Vector3(1.0, 2.3, 2.0), yaw)
	_box(_turn(at, yaw, Vector3(0, 4.1, -1.7)), Vector3(4.4, 1.9, 0.25), paint, true, yaw)


## A half-round corrugated hangar open to the front; walk and drive in.
func _hangar(at: Vector3, radius: float, length: float, color: Color) -> void:
	var steps := 10
	for i in steps:
		var a := PI * float(i) / steps
		var b := PI * float(i + 1) / steps
		var p := Vector3(cos(a) * radius, sin(a) * radius * 0.75, 0)
		var q := Vector3(cos(b) * radius, sin(b) * radius * 0.75, 0)
		var mid := (p + q) * 0.5
		var normal := Vector3(mid.x, mid.y * 1.4, 0).normalized()
		var tint := color.darkened(0.1 * (i % 2))
		for half: float in [-1.0, 1.0]:
			if i == 6 and half > 0.0:
				continue
			var z0 := Vector3(0, 0, minf(half * length * 0.5, 0.0))
			var z1 := z0 + Vector3(0, 0, length * 0.5)
			_face(_st, at + p + z0, at + p + z1, at + q + z1, at + q + z0, tint, normal)
			_face(_st, at + p * 0.985 + z0, at + p * 0.985 + z1, at + q * 0.985 + z1, at + q * 0.985 + z0, tint.darkened(0.35), -normal)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(p.distance_to(q) + 0.1, 0.25, length)
		shape.shape = box
		shape.transform = Transform3D(Basis(Vector3.BACK, atan2(q.y - p.y, q.x - p.x)), at + mid)
		_body.add_child(shape)
	for i in 3:
		var z := -length * 0.5 + i * length * 0.5
		for k in 6:
			var a := PI * float(k) / 6
			var b := PI * float(k + 1) / 6
			JunkyardMeshes.rod(_st, at + Vector3(cos(a) * radius, sin(a) * radius * 0.75, z), at + Vector3(cos(b) * radius, sin(b) * radius * 0.75, z), 0.2, JunkyardMeshes.IRON, 5)
	_box(at + Vector3(0, 2.4, -length * 0.5), Vector3(radius * 1.8, 4.8, 0.25), color.darkened(0.2))
	_crates(at + Vector3(-6, 0, -7), 4)
	_barrels(at + Vector3(6, 0, -8), 4)
	_light(at + Vector3(0, 6.5, 0), 15.0, 2.5)
	_neon(at + Vector3(0, 7.6, 0), Vector3(2.2, 0.12, 0.6), LAMP)


## A twin-engined cargo plane, nose towards local -X, one wing broken off.
func _plane(at: Vector3, yaw: float) -> void:
	var body := WHITE.darkened(0.08)
	var p := func(offset: Vector3) -> Vector3: return _turn(at, yaw, offset)
	IslandMeshes.add_prism(_st, p.call(Vector3(-9, 2.3, 0)), p.call(Vector3(5, 2.3, 0)), 1.6, 1.6, 12, body, body)
	IslandMeshes.add_prism(_st, p.call(Vector3(-9, 2.3, 0)), p.call(Vector3(-12, 1.9, 0)), 1.6, 0.5, 12, RED, RED)
	IslandMeshes.add_prism(_st, p.call(Vector3(5, 2.3, 0)), p.call(Vector3(12.5, 3.2, 0)), 1.6, 0.4, 12, body, body.darkened(0.1))
	_box(p.call(Vector3(-8.6, 3.35, 0)), Vector3(1.6, 0.8, 2.2), JunkyardMeshes.GLASS, false, yaw)
	_box(p.call(Vector3(-2, 3.5, -8)), Vector3(3.2, 0.3, 13), body, true, yaw)
	_box(p.call(Vector3(-1, 0.3, 9)), Vector3(3.2, 0.3, 11), body.darkened(0.06), true, yaw + 0.35)
	_box(p.call(Vector3(-2, 3.5, 2.6)), Vector3(3.2, 0.3, 2.4), body, false, yaw)
	for z: float in [-5.0, 8.0]:
		var y := 3.2 if z < 0.0 else 0.8
		IslandMeshes.add_prism(_st, p.call(Vector3(-1, y, z)), p.call(Vector3(-4.6, y, z)), 0.8, 0.6, 10, RED, JunkyardMeshes.DARK)
		for blade in 3:
			var d := Vector3(0, cos(blade * TAU / 3.0), sin(blade * TAU / 3.0)) * 1.4
			JunkyardMeshes.rod(_st, p.call(Vector3(-4.7, y, z)), p.call(Vector3(-4.7, y, z) + d), 0.1, JunkyardMeshes.IRON, 4)
	_box(p.call(Vector3(11.5, 5.2, 0)), Vector3(2.4, 3.8, 0.25), RED, false, yaw)
	_box(p.call(Vector3(11.5, 3.5, 0)), Vector3(1.9, 0.2, 7.5), body, false, yaw)
	for i in 5:
		for side: float in [-1.0, 1.0]:
			_box(p.call(Vector3(-5 + i * 2, 2.8, side * 1.55)), Vector3(0.6, 0.55, 0.1), JunkyardMeshes.GLASS, false, yaw)
	for x: float in [-8.0, 0.0]:
		JunkyardMeshes.rod(_st, p.call(Vector3(x, 1.2, 0)), p.call(Vector3(x, 0.3, 0)), 0.12, JunkyardMeshes.IRON, 5)
		JunkyardMeshes.rod(_st, p.call(Vector3(x, 0.4, -0.3)), p.call(Vector3(x, 0.4, 0.3)), 0.4, JunkyardMeshes.RUBBER, 10)
	_collide(p.call(Vector3(-2, 2.3, 0)), Vector3(19, 3.0, 2.9), yaw)


## One tilted solar table, about chest high at the front; `broken` lies flat.
func _panel(at: Vector3, broken: bool) -> void:
	var low := 0.25 if broken else 0.75
	var high := 0.35 if broken else 2.5
	var a := at + Vector3(-4.6, high, -1.5)
	var b := at + Vector3(4.6, high, -1.5)
	var c := at + Vector3(4.6, low, 1.5)
	var d := at + Vector3(-4.6, low, 1.5)
	var up := (d - a).cross(b - a).normalized()
	_face(_st, a, b, c, d, SOLAR.lightened(0.12 if broken else 0.0), up)
	_face(_st, a + Vector3.DOWN * 0.08, b + Vector3.DOWN * 0.08, c + Vector3.DOWN * 0.08, d + Vector3.DOWN * 0.08, JunkyardMeshes.IRON, -up)
	for i in 5:
		var t := i / 4.0
		JunkyardMeshes.rod(_st, a.lerp(b, t) + up * 0.02, d.lerp(c, t) + up * 0.02, 0.05, CREAM, 4)
	JunkyardMeshes.rod(_st, a + up * 0.02, b + up * 0.02, 0.05, CREAM, 4)
	JunkyardMeshes.rod(_st, d + up * 0.02, c + up * 0.02, 0.05, CREAM, 4)
	if not broken:
		for x: float in [-3.2, 3.2]:
			JunkyardMeshes.rod(_st, at + Vector3(x, 0, -1), at + Vector3(x, 2.2, -1), 0.09, JunkyardMeshes.IRON, 5)
	_collide(at + Vector3.UP * high * 0.4, Vector3(9.2, high * 0.8, 2.4))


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
		var n := Vector3(-u.z, 0, u.x)
		JunkyardMeshes.sheet(_st, a, u, Vector3.UP, n, a.distance_to(b), size.y, color)
	JunkyardMeshes.box(_st, base + Vector3(0, size.y + 0.1, 0), Vector3(size.x + 0.6, 0.2, size.z + 0.6), color.darkened(0.2))
	JunkyardMeshes.box(_st, base + Vector3(0, 1.1, h.z + 0.08), Vector3(1.1, 2.2, 0.06), JunkyardMeshes.IRON)
	for x in [-0.62, 0.62]:
		JunkyardMeshes.box(_st, base + Vector3(x, 1.16, h.z + 0.15), Vector3(0.13, 2.32, 0.16), CREAM)
	JunkyardMeshes.box(_st, base + Vector3(0, 2.32, h.z + 0.15), Vector3(1.38, 0.13, 0.16), CREAM)
	JunkyardMeshes.box(_st, base + Vector3(0.36, 1.1, h.z + 0.2), Vector3(0.14, 0.15, 0.12), JunkyardMeshes.HAZARD)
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
		var spot := at + Vector3((i % 3 - 1) * 0.72, 0, (i >> 1) * 0.71)
		spot += Vector3(_rng.randf_range(-0.04, 0.04), 0, _rng.randf_range(-0.04, 0.04))
		var color: Color = [RED, TEAL, OLIVE, Color(0.2, 0.3, 0.55, 0.4)][_rng.randi() % 4]
		IslandMeshes.add_prism(_st, spot, spot + Vector3(0, 0.9, 0), 0.29, 0.29, 10, color, color.darkened(0.25))
		for y in [0.19, 0.72]:
			JunkyardMeshes.rod(_st, spot + Vector3.UP * y, spot + Vector3.UP * (y + 0.04), 0.31, JunkyardMeshes.IRON, 10)
		_collide(spot + Vector3.UP * 0.45, Vector3(0.56, 0.9, 0.56))


func _crates(at: Vector3, count: int) -> void:
	var tops := Vector2.ZERO
	for i in count:
		var column := i % 2
		var size := _rng.randf_range(0.88, 1.04)
		var spot := at + Vector3(column * 1.2, tops[column] + size * 0.5, 0)
		tops[column] += size
		var wood := JunkyardMeshes.WOOD.darkened(_rng.randf_range(0.0, 0.2))
		var yaw := _rng.randf_range(-0.12, 0.12)
		_box(spot, Vector3.ONE * size, wood, true, yaw)
		for edge: float in [-0.36, 0.36]:
			var center := spot + Basis(Vector3.UP, yaw) * Vector3.RIGHT * edge * size
			_box(center, Vector3(0.062, size + 0.012, size + 0.024), JunkyardMeshes.IRON, false, yaw)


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

