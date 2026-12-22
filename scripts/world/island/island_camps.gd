class_name IslandCamps
extends Node3D
## Builds the eight candidate camp sites: the flattened pad the height field cut,
## a gravel surface on top of it, perimeter stakes, a name board and a locator
## mast.
##
## These are placeholders for player-owned territory, not settlements: there are
## no buildings, no storage and no fuel works here yet.

var heightfield: IslandHeightfield

var _pad_material: Material
var _post_material: Material
var _sign_material: Material
var _mast_material: Material

@export_group("Look")
var pad_color: Color = Color("d6a878")
## Weathered timber, not painted white: the stakes and posts are the brightest
## thing on a camp and used to read as snow at a distance.
var post_color: Color = Color(0.78, 0.64, 0.46)
var sign_color: Color = Color(0.56, 0.36, 0.24)
var mast_color: Color = Color(0.74, 0.76, 0.8)


func build(field: IslandHeightfield) -> void:
	if field == null:
		push_error("IslandCamps: no height field.")
		return

	heightfield = field
	_init_materials()

	for camp: Dictionary in field.camps:
		_build_camp(camp)


func _init_materials() -> void:
	# Plain and unsnapped: the palette's sand reads greenish on a disc this wide.
	var ground := StandardMaterial3D.new()
	ground.albedo_color = pad_color
	ground.roughness = 1.0
	ground.metallic_specular = 0.0
	_pad_material = ground
	_post_material = _make_material(post_color, 0.8)
	_sign_material = _make_material(sign_color, 0.95)
	_mast_material = _make_material(mast_color, 0.7)


func _add_box_collider(parent: Node3D, size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	parent.add_child(body)


## A toon-shaded prop material (see `IslandMaterials.prop`).
func _make_material(color: Color, roughness: float) -> Material:
	return IslandMaterials.prop(color, roughness)


func _build_camp(camp: Dictionary) -> void:
	var radius: float = camp["radius"]
	var center := Vector3(float(camp["x"]), float(camp["height"]), float(camp["z"]))
	var node := Node3D.new()
	node.name = String(camp["name"]).replace(" ", "")
	node.position = center
	add_child(node)

	# A flat gravel pad, just proud of the flattened terrain so it reads as a
	# prepared clearing from the road.
	var pad_mesh := CylinderMesh.new()
	pad_mesh.top_radius = radius
	pad_mesh.bottom_radius = radius
	pad_mesh.height = 0.4
	pad_mesh.radial_segments = 32
	pad_mesh.rings = 1
	var pad := MeshInstance3D.new()
	pad.name = "Pad"
	pad.mesh = pad_mesh
	pad.material_override = _pad_material
	pad.position = Vector3(0.0, -0.14, 0.0)
	node.add_child(pad)

	_build_stakes(node, radius)
	_build_board(node, camp, radius, _access_bearing(center))
	_build_mast(node, radius)
	# The mast stays visible from far off; the small parts do not.
	for part: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
		part.visibility_range_end = 2500.0 if part.name == &"Mast" or part == pad else 700.0


## Yaw whose local +Z points from the camp towards the nearest road. The name
## board is stood on that side and turned outwards, so a driver arriving at the
## camp reads the front of the text rather than its back.
func _access_bearing(center: Vector3) -> float:
	var nearest := INF
	var offset := Vector2.ZERO

	for road: Dictionary in heightfield.roads:
		var points: PackedVector3Array = road["points"]
		for point in points:
			var delta := Vector2(point.x - center.x, point.z - center.z)
			var distance := delta.length_squared()
			if distance < nearest:
				nearest = distance
				offset = delta

	if nearest == INF or nearest < 0.0001:
		return 0.0

	return atan2(offset.x, offset.y)


func _build_stakes(node: Node3D, radius: float) -> void:
	var stake := BoxMesh.new()
	stake.size = Vector3(0.16, 1.1, 0.16)

	for index in 8:
		var angle := TAU * float(index) / 8.0
		var instance := MeshInstance3D.new()
		instance.mesh = stake
		instance.material_override = _post_material
		instance.position = Vector3(cos(angle) * radius * 0.94, 0.55, sin(angle) * radius * 0.94)
		node.add_child(instance)


func _build_board(node: Node3D, camp: Dictionary, radius: float, facing: float) -> void:
	var board := Node3D.new()
	board.name = "Board"
	board.position = Vector3(sin(facing), 0.0, cos(facing)) * radius * 1.06
	board.rotation.y = facing
	node.add_child(board)

	for side: float in [-1.6, 1.6]:
		var post_mesh := BoxMesh.new()
		post_mesh.size = Vector3(0.16, 2.4, 0.16)
		var post := MeshInstance3D.new()
		post.mesh = post_mesh
		post.material_override = _post_material
		post.position = Vector3(side, 1.2, 0.0)
		board.add_child(post)

	var panel_mesh := BoxMesh.new()
	panel_mesh.size = Vector3(3.8, 1.5, 0.14)
	var panel := MeshInstance3D.new()
	panel.mesh = panel_mesh
	panel.material_override = _sign_material
	panel.position = Vector3(0.0, 2.0, 0.0)
	board.add_child(panel)

	# The board is solid: a panel the car can drive through makes the marker read
	# as scenery rather than as a sign.
	_add_box_collider(board, Vector3(3.8, 1.5, 0.14), Vector3(0.0, 2.0, 0.0))
	for side: float in [-1.6, 1.6]:
		_add_box_collider(board, Vector3(0.16, 2.4, 0.16), Vector3(side, 1.2, 0.0))

	var title := Label3D.new()
	title.text = String(camp["name"])
	title.font_size = 48
	title.pixel_size = 0.008
	title.modulate = Color(0.94, 0.9, 0.82)
	title.shaded = false
	title.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	# Single-sided: seen from behind, a double-sided Label3D draws its text
	# mirrored, which is exactly what a sign never does.
	title.double_sided = false
	title.position = Vector3(0.0, 2.22, 0.09)
	board.add_child(title)

	var detail := Label3D.new()
	detail.text = String(camp["access"]).to_upper() + " ACCESS"
	detail.font_size = 30
	detail.pixel_size = 0.008
	detail.modulate = Color(0.8, 0.74, 0.62)
	detail.shaded = false
	detail.double_sided = false
	detail.position = Vector3(0.0, 1.74, 0.09)
	board.add_child(detail)


func _build_mast(node: Node3D, radius: float) -> void:
	var mast_mesh := CylinderMesh.new()
	mast_mesh.top_radius = 0.08
	mast_mesh.bottom_radius = 0.14
	mast_mesh.height = 7.0
	mast_mesh.radial_segments = 6

	var mast := MeshInstance3D.new()
	mast.name = "Mast"
	mast.mesh = mast_mesh
	mast.material_override = _mast_material
	mast.position = Vector3(radius * 0.7, 3.5, radius * 0.7)
	node.add_child(mast)
	_add_box_collider(node, Vector3(0.3, 7.0, 0.3), Vector3(radius * 0.7, 3.5, radius * 0.7))

	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = Vector3(0.5, 0.5, 0.5)
	var lamp_material := StandardMaterial3D.new()
	lamp_material.albedo_color = Color(1.0, 0.72, 0.4)
	lamp_material.emission_enabled = true
	lamp_material.emission = Color(1.0, 0.62, 0.3)
	lamp_material.emission_energy_multiplier = 1.6

	var lamp := MeshInstance3D.new()
	lamp.mesh = lamp_mesh
	lamp.material_override = lamp_material
	lamp.position = Vector3(radius * 0.7, 7.1, radius * 0.7)
	node.add_child(lamp)
