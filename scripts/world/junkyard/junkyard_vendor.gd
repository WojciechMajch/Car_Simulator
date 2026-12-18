class_name JunkyardVendor
extends Node3D
## The junkyard worker behind the counter: overalls, trucker cap, full beard,
## work gloves and a beer belly, built from low-poly boxes and prisms. Each
## yard's seed picks the colours, beard and cap. He breathes, crosses his arms,
## scratches his head and turns his head to a player within `look_range`.
##
## Looking at him on foot offers "[E] Talk"; E opens the yard's shop (see
## VehicleInteraction). Model space: feet at the origin, facing +Z.

const TALK_PROMPT := "[E] Talk"
const GREETING := "What'cha need?"

const SKIN: Array[Color] = [Color(0.87, 0.66, 0.5), Color(0.72, 0.5, 0.36), Color(0.52, 0.35, 0.24)]
const DENIM: Array[Color] = [Color(0.25, 0.33, 0.48), Color(0.46, 0.33, 0.2), Color(0.38, 0.4, 0.28), Color(0.42, 0.42, 0.42)]
const SHIRTS: Array[Color] = [Color(0.66, 0.2, 0.16), Color(0.88, 0.85, 0.78), Color(0.7, 0.58, 0.4), Color(0.3, 0.42, 0.55)]
const BEARDS: Array[Color] = [Color(0.25, 0.17, 0.1), Color(0.55, 0.28, 0.12), Color(0.62, 0.6, 0.56)]
const CAPS: Array[Color] = [Color(0.72, 0.16, 0.12), Color(0.2, 0.3, 0.5), Color(0.12, 0.12, 0.12), Color(0.85, 0.45, 0.15)]
const GLOVE := Color(0.72, 0.55, 0.32)
const BOOT := Color(0.28, 0.18, 0.11)
const OIL := Color(0.1, 0.09, 0.08)

@export var junkyard: Junkyard
@export_range(1.0, 15.0, 0.5, "suffix:m") var look_range: float = 5.0
@export_range(1.0, 8.0, 0.1, "suffix:m") var talk_range: float = 4.0
## 0 = the yard's seed.
@export var variation_seed: int = 0

var resolved_seed: int = 0
## "rest", "crossed" or "scratch".
var pose: StringName = &"rest"

var _rng := RandomNumberGenerator.new()
var _torso: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _bubble: Label3D
var _time: float = 0.0
var _pose_left: float = 3.0
var _bubble_left: float = 0.0


func _ready() -> void:
	if junkyard == null:
		var node: Node = get_parent()
		while node != null and not node is Junkyard:
			node = node.get_parent()
		junkyard = node as Junkyard
	resolved_seed = variation_seed
	if resolved_seed == 0:
		resolved_seed = junkyard.get_variation_seed() if junkyard != null else 1
	_rng.seed = resolved_seed
	_build()
	_time = _rng.randf() * 10.0


func get_interaction_prompt(_interaction: Node) -> String:
	return TALK_PROMPT if junkyard != null else ""


## Opens the shop for the player behind `interaction` and says hello.
func talk(interaction: VehicleInteraction) -> void:
	var equipment: PlayerEquipment = interaction.get_equipment()
	if equipment == null or junkyard == null:
		return
	equipment.open_shop(junkyard, interaction)
	_bubble.visible = true
	_bubble_left = 2.5
	pose = &"rest"
	_pose_left = 3.0


func _process(delta: float) -> void:
	_bubble_left -= delta
	if _bubble.visible and _bubble_left <= 0.0:
		_bubble.visible = false
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(global_position) > 60.0 * 60.0:
		return
	_time += delta
	_pose_left -= delta
	if _pose_left <= 0.0:
		_next_pose()
	# Breathing: the belly swells, the shoulders rise.
	var breath := sin(_time * 1.7)
	_torso.scale = Vector3(1.0 + breath * 0.012, 1.0 + breath * 0.008, 1.0 + breath * 0.03)
	_torso.position.y = 0.95 + breath * 0.006
	var weight := minf(1.0, delta * 4.0)
	for side in 2:
		var target: Array = _arm_pose(side)
		_arms[side].rotation = _arms[side].rotation.lerp(target[0], weight)
		_forearms[side].rotation = _forearms[side].rotation.lerp(target[1], weight)
	_turn_head(camera.global_position, weight)


## Shoulder and elbow rotations for arm `side` (0 = his right, -X; 1 = his left).
func _arm_pose(side: int) -> Array:
	var side_sign := -1.0 if side == 0 else 1.0
	match pose:
		&"crossed":
			return [Vector3(-0.45, -side_sign * 1.05, side_sign * 0.1), Vector3(-1.75 + (0.08 if side == 0 else 0.0), 0, 0)]
		&"scratch":
			if side == 0:
				# Upper arm out and up, forearm folded in over the cap, rubbing.
				var rub := sin(_time * 14.0) * 0.12
				return [Vector3(-0.2, 0, -2.55), Vector3(0, 0, -2.6 + rub)]
	return [Vector3(-0.08, 0, side_sign * 0.14), Vector3(-0.2, 0, 0)]


func _next_pose() -> void:
	var roll := _rng.randf()
	if pose != &"rest":
		pose = &"rest"
		_pose_left = _rng.randf_range(3.0, 6.0)
	elif roll < 0.6:
		pose = &"crossed"
		_pose_left = _rng.randf_range(5.0, 9.0)
	else:
		pose = &"scratch"
		_pose_left = _rng.randf_range(1.8, 2.8)


func _turn_head(target: Vector3, weight: float) -> void:
	var yaw := 0.0
	var pitch := 0.0
	if pose == &"scratch":
		pitch = -0.15
	var at: Vector3 = _head.global_position
	if at.distance_to(target) < look_range:
		var local: Vector3 = (global_basis.inverse() * (target - at))
		yaw = clampf(atan2(local.x, local.z), -1.2, 1.2)
		pitch = clampf(-atan2(local.y, Vector2(local.x, local.z).length()), -0.4, 0.35)
	_head.rotation = _head.rotation.lerp(Vector3(pitch, yaw, -0.18 if pose == &"scratch" else 0.0), weight)


# --- model -----------------------------------------------------------------


func _build() -> void:
	var skin: Color = SKIN[_rng.randi() % SKIN.size()]
	var denim: Color = DENIM[_rng.randi() % DENIM.size()]
	var coverall: bool = _rng.randf() < 0.4
	var shirt: Color = denim.lightened(0.08) if coverall else SHIRTS[_rng.randi() % SHIRTS.size()]
	var beard: Color = BEARDS[_rng.randi() % BEARDS.size()]
	var beard_length: float = _rng.randf_range(0.1, 0.2)
	var cap: Color = CAPS[_rng.randi() % CAPS.size()]
	var mesh_front: bool = _rng.randf() < 0.5
	var belly: float = _rng.randf_range(0.2, 0.27)
	var material := IslandMaterials.load_or(
		"res://resources/materials/vegetation_toon.tres", IslandMaterials.prop(Color.WHITE, 0.8))

	# Legs, boots, hips; the rag hangs from the back pocket.
	var st := IslandMeshes.begin()
	for x: float in [-0.13, 0.13]:
		IslandMeshes.add_prism(st, Vector3(x, 0.1, 0), Vector3(x, 0.9, 0), 0.105, 0.115, 6, denim, denim.darkened(0.15))
		IslandMeshes.add_box(st, Vector3(x, 0.06, 0.05), Vector3(0.16, 0.12, 0.3), BOOT)
	IslandMeshes.add_box(st, Vector3(0, 0.93, 0), Vector3(0.44, 0.2, 0.28), denim)
	IslandMeshes.add_box(st, Vector3(0.12, 0.78, -0.15), Vector3(0.12, 0.26, 0.02), Color(0.7, 0.18, 0.12))
	if coverall:
		for i in 3:
			IslandMeshes.add_box(st, Vector3(_rng.randf_range(-0.18, 0.18), _rng.randf_range(0.3, 0.8), 0.12), Vector3(0.08, 0.06, 0.02), OIL)
	_part("Legs", st, material, self)

	_torso = Node3D.new()
	_torso.name = "Torso"
	_torso.position = Vector3(0, 0.95, 0)
	add_child(_torso)
	st = IslandMeshes.begin()
	IslandMeshes.add_box(st, Vector3(0, 0.38, 0), Vector3(0.5, 0.42, 0.3), shirt)
	IslandMeshes.add_blob(st, _rng, Vector3(0, 0.14, 0.07), Vector3(0.27, 0.22, belly), 0.04, denim.darkened(0.05), denim)
	IslandMeshes.add_box(st, Vector3(0, 0.36, 0.15), Vector3(0.3, 0.3, 0.04), denim)
	for x: float in [-0.12, 0.12]:
		IslandMeshes.add_box(st, Vector3(x, 0.52, 0.0), Vector3(0.05, 0.03, 0.32), denim)
	IslandMeshes.add_box(st, Vector3(0.06, 0.42, 0.18), Vector3(0.08, 0.08, 0.02), denim.darkened(0.2))
	if coverall:
		IslandMeshes.add_box(st, Vector3(-0.1, 0.3, 0.2), Vector3(0.1, 0.07, 0.02), OIL)
	_part("Body", st, material, _torso)

	for side in 2:
		var side_sign := -1.0 if side == 0 else 1.0
		var arm := Node3D.new()
		arm.name = "Arm%d" % side
		arm.position = Vector3(side_sign * 0.3, 0.54, 0)
		_torso.add_child(arm)
		st = IslandMeshes.begin()
		IslandMeshes.add_prism(st, Vector3(0, 0.02, 0), Vector3(0, -0.3, 0), 0.075, 0.068, 6, shirt, shirt.darkened(0.1))
		_part("Upper", st, material, arm)
		var forearm := Node3D.new()
		forearm.name = "Forearm"
		forearm.position = Vector3(0, -0.3, 0)
		arm.add_child(forearm)
		st = IslandMeshes.begin()
		var sleeve: Color = shirt if coverall else skin
		IslandMeshes.add_prism(st, Vector3.ZERO, Vector3(0, -0.24, 0), 0.062, 0.052, 6, sleeve, sleeve.darkened(0.1))
		IslandMeshes.add_box(st, Vector3(0, -0.3, 0.01), Vector3(0.11, 0.13, 0.09), GLOVE)
		IslandMeshes.add_box(st, Vector3(0, -0.25, 0.01), Vector3(0.13, 0.04, 0.11), GLOVE.darkened(0.15))
		_part("Lower", st, material, forearm)
		_arms.append(arm)
		_forearms.append(forearm)

	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0, 0.62, 0.02)
	_torso.add_child(_head)
	st = IslandMeshes.begin()
	IslandMeshes.add_prism(st, Vector3(0, -0.04, 0), Vector3(0, 0.06, 0), 0.075, 0.075, 6, skin, skin)
	IslandMeshes.add_box(st, Vector3(0, 0.16, 0), Vector3(0.22, 0.25, 0.23), skin)
	IslandMeshes.add_box(st, Vector3(0, 0.15, 0.125), Vector3(0.04, 0.06, 0.04), skin.darkened(0.08))
	for x: float in [-0.055, 0.055]:
		IslandMeshes.add_box(st, Vector3(x, 0.2, 0.116), Vector3(0.035, 0.025, 0.01), Color(0.08, 0.06, 0.05))
		IslandMeshes.add_box(st, Vector3(x, 0.235, 0.117), Vector3(0.06, 0.02, 0.01), beard.darkened(0.2))
	# Full beard from ear to ear, with a moustache.
	IslandMeshes.add_box(st, Vector3(0, 0.07 - beard_length * 0.3, 0.07), Vector3(0.24, 0.1 + beard_length, 0.14), beard)
	IslandMeshes.add_box(st, Vector3(0, 0.115, 0.127), Vector3(0.12, 0.03, 0.02), beard.darkened(0.1))
	for x: float in [-0.112, 0.112]:
		IslandMeshes.add_box(st, Vector3(x, 0.15, 0.02), Vector3(0.02, 0.12, 0.12), beard)
	# Toothpick in the corner of the mouth.
	JunkyardMeshes.rod(st, Vector3(0.03, 0.1, 0.14), Vector3(0.09, 0.11, 0.2), 0.005, Color(0.85, 0.75, 0.55), 3)
	# Trucker cap: crown, a pale front panel and the brim.
	IslandMeshes.add_prism(st, Vector3(0, 0.27, -0.005), Vector3(0, 0.35, -0.005), 0.13, 0.11, 8, cap, cap.darkened(0.1))
	if mesh_front:
		IslandMeshes.add_box(st, Vector3(0, 0.31, 0.1), Vector3(0.16, 0.07, 0.04), Color(0.92, 0.9, 0.84))
	IslandMeshes.add_box(st, Vector3(0, 0.275, 0.17), Vector3(0.2, 0.02, 0.14), cap.darkened(0.15))
	_part("Face", st, material, _head)

	var area := Area3D.new()
	area.name = "TalkArea"
	area.collision_layer = ItemPickup.QUERY_LAYER
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta(&"talker", self)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.65, 1.9, 0.5)
	shape.shape = box
	shape.position = Vector3(0, 0.95, 0)
	area.add_child(shape)
	add_child(area)

	_bubble = Label3D.new()
	_bubble.name = "SpeechBubble"
	_bubble.text = GREETING
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.position = Vector3(0, 2.15, 0)
	_bubble.font_size = 40
	_bubble.pixel_size = 0.005
	_bubble.outline_size = 10
	_bubble.modulate = Color(0.12, 0.1, 0.08)
	_bubble.outline_modulate = Color(0.98, 0.95, 0.88)
	_bubble.no_depth_test = true
	_bubble.visible = false
	add_child(_bubble)


func _part(part_name: String, st: SurfaceTool, material: Material, parent: Node3D) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = part_name
	mesh.mesh = st.commit()
	mesh.material_override = material
	mesh.visibility_range_end = 120.0
	parent.add_child(mesh)
