class_name IslandRuins
extends RefCounted
## The roadside ruins of the old highway: the gas station, the patrol shed, the
## sealed tunnel portal and the broken end above the gorge. Built on `IslandPois`
## sites, whose local +Z faces the road.

const SEED := 424242
const VIEW_RANGE := 1100.0

var _rng := RandomNumberGenerator.new()
var _concrete: Material = _make_material(Color(0.84, 0.79, 0.7), 0.95)
var _rusty: Material = _make_material(Color(0.68, 0.33, 0.2), 0.8, true)
var _dark: Material = _make_material(Color(0.05, 0.05, 0.07), 1.0)
var _warning: Material = _make_material(Color(0.98, 0.76, 0.2), 0.8)
var _rock: Material = _make_material(Color(0.7, 0.46, 0.36), 0.98)


func build(kind: String, site: Node3D) -> void:
	_rng.seed = SEED
	match kind:
		"gas_ruin": _gas_station(site)
		"shed_ruin": _patrol_shed(site)
		"sealed_tunnel": _sealed_tunnel(site)
		"cliff_end": _cliff_end(site)


## A child of the site turned by `yaw`, for a ruin modelled with another front.
func _turned(site: Node3D, yaw: float) -> Node3D:
	var node := Node3D.new()
	node.name = "Ruin"
	node.rotation.y = yaw
	site.add_child(node)
	return node


## The abandoned gas station beside the highway: a cracked forecourt, a faded
## red-and-white canopy on four pillars (one buckled), two pump islands, a shop
## with blind windows and a sagging roof edge, and a tall price sign at the road.
func _gas_station(site: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 404
	var ruin := _turned(site, -PI * 0.5)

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

## A roadside patrol shed whose roof has slid off its walls.
func _patrol_shed(site: Node3D) -> void:
	var ruin := _turned(site, -PI * 0.5 + 0.18)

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

## The sealed tunnel portal at the end of its spur. Local -Z points into the
## mountain, so everything is built facing back down the road.
func _sealed_tunnel(site: Node3D) -> void:
	var portal := _turned(site, 0.0)

	# Facade: two side blocks and a header, leaving an 18 x 9 m opening.
	var side_block := BoxMesh.new()
	side_block.size = Vector3(7.0, 13.0, 4.0)
	for x: float in [-12.5, 12.5]:
		_add_mesh(portal, side_block, _concrete, Vector3(x, 6.5, 0.0))
		_add_box_collider(portal, side_block.size, Vector3(x, 6.5, 0.0))

	var header := BoxMesh.new()
	header.size = Vector3(32.0, 8.0, 4.0)
	_add_mesh(portal, header, _concrete, Vector3(0.0, 13.0, 0.0))
	_add_box_collider(portal, header.size, Vector3(0.0, 13.0, 0.0))

	# Approach retaining walls, stepping down towards the road.
	var wing := BoxMesh.new()
	wing.size = Vector3(1.2, 7.0, 22.0)
	for x: float in [-9.5, 9.5]:
		_add_mesh(portal, wing, _concrete, Vector3(x, 3.5, 12.0))
		_add_box_collider(portal, wing.size, Vector3(x, 3.5, 12.0))

	# The dark throat behind the gates, so no daylight comes through the seams.
	var throat := BoxMesh.new()
	throat.size = Vector3(18.0, 9.0, 1.0)
	_add_mesh(portal, throat, _dark, Vector3(0.0, 4.5, -0.6))

	# Heavy steel gates, chained shut.
	var leaf := BoxMesh.new()
	leaf.size = Vector3(8.9, 8.8, 0.5)
	for x: float in [-4.55, 4.55]:
		var gate := _add_mesh(portal, leaf, _rusty, Vector3(x, 4.4, 0.4))
		for diagonal: float in [-1.0, 1.0]:
			var brace := BoxMesh.new()
			brace.size = Vector3(0.3, 10.4, 0.24)
			var instance := _add_mesh(
				portal, brace, _rusty, Vector3(x, 4.4, 0.72)
			)
			instance.rotation.z = diagonal * deg_to_rad(38.0)

	# Concrete bollards in front of the gates, and the rubble of the last
	# collapse spilling out of the mouth.
	var bollard := BoxMesh.new()
	bollard.size = Vector3(1.8, 1.1, 0.8)
	for index in 5:
		var x := -8.0 + float(index) * 4.0
		_add_mesh(portal, bollard, _concrete, Vector3(x, 0.55, 4.6))

	var rubble := SphereMesh.new()
	rubble.radius = 1.1
	rubble.height = 1.6
	rubble.radial_segments = 6
	rubble.rings = 3
	for index in 14:
		var x := _rng.randf_range(-7.5, 7.5)
		var z := _rng.randf_range(5.2, 9.5)
		var size := _rng.randf_range(0.5, 1.6)
		var instance := _add_mesh(portal, rubble, _rock, Vector3(x, size * 0.5, z))
		instance.scale = Vector3(size, size * _rng.randf_range(0.7, 1.2), size)
		instance.rotation = Vector3(_rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU), 0.0)

	# Blocked-road hardware: a striped plank across the approach, and a sign.
	var plank := BoxMesh.new()
	plank.size = Vector3(24.0, 0.3, 0.25)
	_add_mesh(portal, plank, _warning, Vector3(0.0, 1.1, 11.0))

	var sign_post := BoxMesh.new()
	sign_post.size = Vector3(0.14, 2.6, 0.14)
	_add_mesh(portal, sign_post, _rusty, Vector3(-11.0, 1.3, 9.0))

	var sign_panel := BoxMesh.new()
	sign_panel.size = Vector3(4.2, 1.6, 0.12)
	_add_mesh(portal, sign_panel, _warning, Vector3(-8.4, 2.6, 9.0))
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
		_add_mesh(portal, lamp, lamp_material, Vector3(x, 8.4, 2.2))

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

## The broken end of the gorge spur: the paving stops at the cliff, the barrier is
## torn open and a crooked sign warns about the drop.
func _cliff_end(site: Node3D) -> void:
	var node := _turned(site, PI)

	var barrier := BoxMesh.new()
	barrier.size = Vector3(3.4, 1.0, 0.8)
	var yaw_step := 0.35
	for index in 4:
		var x := -5.1 + float(index) * 3.4
		var instance := _add_mesh(node, barrier, _concrete, Vector3(x, 0.5, -3.0))
		instance.rotation.y = yaw_step * float(index) - 0.5

	var plank := BoxMesh.new()
	plank.size = Vector3(16.0, 0.25, 0.22)
	var plank_instance := _add_mesh(node, plank, _warning, Vector3(0.0, 1.15, -5.0))
	plank_instance.rotation.y = deg_to_rad(6.0)

	var post := BoxMesh.new()
	post.size = Vector3(0.14, 2.4, 0.14)
	_add_mesh(node, post, _rusty, Vector3(-7.0, 1.2, -6.0))

	var sign_panel := BoxMesh.new()
	sign_panel.size = Vector3(4.4, 1.7, 0.12)
	_add_mesh(node, sign_panel, _warning, Vector3(-4.4, 2.4, -6.0))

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
		var instance := _add_mesh(
			node,
			rubble,
			_rock,
			Vector3(_rng.randf_range(-8.0, 8.0), size * 0.5, _rng.randf_range(-1.5, 2.5))
		)
		instance.scale = Vector3(size, size, size)
		instance.rotation = Vector3(_rng.randf_range(0.0, TAU), 0.0, 0.0)


## A toon-shaded prop material (see `IslandMaterials.prop`).
static func _make_material(color: Color, roughness: float, metallic: bool = false) -> Material:
	return IslandMaterials.prop(color, roughness, 0.55 if metallic else 0.0)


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
	instance.visibility_range_end = VIEW_RANGE
	parent.add_child(instance)

	return instance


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
	label.visibility_range_end = 320.0
	label.rotation.y = yaw
	parent.add_child(label)
