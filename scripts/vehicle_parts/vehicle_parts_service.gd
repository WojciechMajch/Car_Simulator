class_name VehiclePartsService
extends Node
## The one authority for engine parts: gives every vehicle its parts state and
## rig, and is the only place parts are installed or removed. Every change is a
## call with the acting player's peer id, their inventory and the vehicle, so a
## multiplayer layer only has to forward these calls to the server.

const GROUP: StringName = &"vehicle_parts_service"
const ERR_ENGINE_RUNNING := "Turn the engine off first"
const ERR_CLOSED := "Open the hood first"
const ERR_NOT_YOURS := "Not your car"
const ERR_INVENTORY_FULL := "Inventory full"
const ERR_MOVING := "The car must stand still"
## Above this speed (m/s) the car counts as moving: no engine swap.
const STANDING_SPEED: float = 0.5
const DEFAULT_LAYOUT_PATH := "res://resources/vehicle_parts/default_layout.tres"

@export var default_layout: VehiclePartsLayout
## Layouts for particular vehicle models (matched by scene path).
@export var layouts: Array[VehiclePartsLayout] = []
@export_range(0.2, 10.0, 0.1, "suffix:s") var install_seconds: float = 2.0
@export_range(0.2, 10.0, 0.1, "suffix:s") var remove_seconds: float = 1.5
## How long F is held to pull or fit a whole engine.
@export_range(1.0, 30.0, 0.5, "suffix:s") var engine_swap_seconds: float = 8.0
## Mixed into every vehicle's parts seed.
@export var world_seed: int = 7031
## Starting wear of cars on display at a junkyard.
@export var junkyard_wear: VehiclePartsWear = preload("res://resources/vehicle_parts/wear_junkyard.tres")
## Starting wear of cars left parked around the island (IslandWorld.parked_vehicles).
@export var parked_wear: VehiclePartsWear = preload("res://resources/vehicle_parts/wear_parked.tres")


static func find(tree: SceneTree) -> VehiclePartsService:
	return tree.get_first_node_in_group(GROUP) as VehiclePartsService if tree != null else null


## The shared part layout, also for engines lying in an inventory.
static func default_layout_resource() -> VehiclePartsLayout:
	return load(DEFAULT_LAYOUT_PATH) as VehiclePartsLayout


func _ready() -> void:
	add_to_group(GROUP)
	if default_layout == null:
		default_layout = default_layout_resource()
	get_tree().node_added.connect(_on_node_added)
	_attach_all.call_deferred()


var _parked: Array = []


func _attach_all() -> void:
	_parked.clear()
	for world: Node in get_tree().root.find_children("*", "Node3D", true, false):
		var parked: Variant = world.get("parked_vehicles")
		if parked is Array:
			_parked.append_array(parked)
	for node: Node in get_tree().root.find_children("*", "RigidBody3D", true, false):
		attach(node)


func _on_node_added(node: Node) -> void:
	if node is RigidBody3D:
		attach.call_deferred(node)


## Gives a vehicle (anything with a Drivetrain) its parts state and rig once.
## `seed_value` 0: derived from the world seed and the vehicle's path.
func attach(vehicle: Node, seed_value: int = 0) -> VehiclePartsState:
	if not is_instance_valid(vehicle) or not vehicle.is_inside_tree():
		return null
	var existing: VehiclePartsState = VehiclePartsState.of(vehicle)
	if existing != null:
		return existing
	var drivetrain := vehicle.get("drivetrain") as Drivetrain
	if drivetrain == null:
		return null
	var state := VehiclePartsState.new()
	state.name = VehiclePartsState.NODE_NAME
	var layout: VehiclePartsLayout = layout_for(vehicle)
	state.setup(
		layout,
		seed_value if seed_value != 0 else hash("%d:%s" % [world_seed, vehicle.get_path()]),
		count_cylinders(vehicle, layout),
		_uses_diesel_engine(vehicle)
	)
	vehicle.add_child(state)
	state.apply_wear(wear_for(vehicle), state.parts_seed)
	state.start_refused.connect(_on_start_refused.bind(vehicle))
	drivetrain.modifiers = state
	var rig := VehiclePartsRig.new()
	rig.name = VehiclePartsRig.NODE_NAME
	vehicle.add_child(rig)
	rig.build(vehicle as Node3D, state, self)
	return state


## How worn a vehicle starts: junkyard stock, parked cars, or null (intact).
func wear_for(vehicle: Node) -> VehiclePartsWear:
	if VehicleOwnership.is_for_sale(vehicle):
		return junkyard_wear
	if _parked.has(vehicle):
		return parked_wear
	return null


## Tells the driver why their engine would not start or cut out.
func _on_start_refused(reason: String, sound: StringName, vehicle: Node) -> void:
	var rig: VehiclePartsRig = VehiclePartsRig.of(vehicle)
	if rig != null:
		rig.play_starter(sound)
	for node: Node in get_tree().get_nodes_in_group(VehicleInteraction.GROUP):
		var interaction := node as VehicleInteraction
		var seat: DriverSeat = interaction.get_occupied_seat() if interaction != null else null
		if seat != null and seat.get_vehicle() == vehicle:
			interaction.show_message(reason)


## Cylinders of the vehicle's engine model (meshes of the per-cylinder slots,
## e.g. spark plugs); the layout's default without an engine model.
static func count_cylinders(vehicle: Node, layout: VehiclePartsLayout) -> int:
	var mount: VehicleEngineMount = mount_of(vehicle)
	# Diesels have no spark plugs to count: the engine item knows its cylinders.
	if mount != null and mount.engine_item != null:
		return mount.engine_item.cylinders
	if mount != null and layout != null:
		for slot: VehiclePartSlot in layout.slots:
			if not slot.per_cylinder:
				continue
			var count: int = 0
			for mesh: Node in mount.find_children("*", "MeshInstance3D", true, false):
				if slot.matches(String(mesh.name)):
					count += 1
			if count > 0:
				return count
	return layout.default_cylinders if layout != null else 4


func layout_for(vehicle: Node) -> VehiclePartsLayout:
	for layout: VehiclePartsLayout in layouts:
		if layout != null and layout.is_for(vehicle.scene_file_path):
			return layout
	return default_layout


## The vehicle's engine mount, or null (cars without an engine model).
static func mount_of(vehicle: Node) -> VehicleEngineMount:
	return vehicle.find_child("EngineMount", true, false) as VehicleEngineMount if vehicle != null else null


func _uses_diesel_engine(vehicle: Node) -> bool:
	var mount: VehicleEngineMount = mount_of(vehicle)
	if mount == null or mount.engine_model == null:
		return false
	if mount.engine_item != null:
		return mount.engine_item.diesel
	var model_path: String = mount.engine_model.resource_path
	return model_path.contains("/V6_Engine/") or model_path.contains("/V8_Engine/")


# --- Rules -------------------------------------------------------------------

## Why `peer_id` cannot work on the vehicle's engine right now ("" if they can).
func work_problem(peer_id: int, vehicle: Node) -> String:
	if not VehicleOwnership.can_drive(vehicle, peer_id):
		return ERR_NOT_YOURS
	var rig: VehiclePartsRig = VehiclePartsRig.of(vehicle)
	if rig == null or not rig.is_open():
		return ERR_CLOSED
	var drivetrain := vehicle.get("drivetrain") as Drivetrain
	if drivetrain != null and drivetrain.is_engine_running():
		return ERR_ENGINE_RUNNING
	return ""


## Takes the part out of `slot_id` into the inventory, keeping its condition.
func remove_part(peer_id: int, inventory: PlayerInventory, vehicle: Node, slot_id: StringName) -> String:
	var state: VehiclePartsState = VehiclePartsState.of(vehicle)
	if state == null or inventory == null or state.get_slot(slot_id) == null:
		return "Nothing to remove"
	var problem: String = work_problem(peer_id, vehicle)
	if not problem.is_empty():
		return problem
	if not state.has_part(slot_id):
		return "No %s fitted" % state.get_slot(slot_id).get_display_name()
	var item: ItemDefinition = state.get_slot(slot_id).item
	if inventory.space_for(item) < 1:
		return ERR_INVENTORY_FULL
	var condition: float = state.take_part(slot_id)
	inventory.try_add(item, 1, {"condition": condition})
	return ""


## Fits the part held in `inventory_slot` into `slot_id`.
func install_part(peer_id: int, inventory: PlayerInventory, vehicle: Node, slot_id: StringName,
		inventory_slot: int) -> String:
	var state: VehiclePartsState = VehiclePartsState.of(vehicle)
	if state == null or inventory == null or state.get_slot(slot_id) == null:
		return "Nothing to install"
	var problem: String = work_problem(peer_id, vehicle)
	if not problem.is_empty():
		return problem
	var slot: VehiclePartSlot = state.get_slot(slot_id)
	if state.has_part(slot_id):
		return "Remove the old %s first" % slot.get_display_name()
	if inventory.item_at(inventory_slot) != slot.item:
		return "Hold a %s to install it" % slot.get_display_name()
	var condition: float = item_condition(inventory, inventory_slot)
	inventory.remove(inventory_slot, 1)
	state.set_condition(slot_id, condition)
	return ""


# --- Whole engines --------------------------------------------------------------

## Why `peer_id` cannot pull or fit an engine now ("" if they can): the part
## rules (owner, hood open, engine off) and the car standing still.
func engine_problem(peer_id: int, vehicle: Node) -> String:
	var problem: String = work_problem(peer_id, vehicle)
	if not problem.is_empty():
		return problem
	var body := vehicle as RigidBody3D
	if body != null and body.linear_velocity.length() > STANDING_SPEED:
		return ERR_MOVING
	return ""


## Why `item` cannot go into the vehicle's bay ("" if it fits).
static func fit_problem(vehicle: Node, item: EngineDefinition) -> String:
	var mount: VehicleEngineMount = mount_of(vehicle)
	if mount == null or mount.fit == null:
		return "This car takes no other engine"
	if item == null:
		return "Hold an engine to install it"
	if not mount.fit.allows(item.engine_type):
		return "The %s does not fit this car (fits: %s)" % [item.item_name, mount.fit.describe()]
	return ""


## Pulls the engine with all its parts into the inventory as one engine item.
func remove_engine(peer_id: int, inventory: PlayerInventory, vehicle: Node) -> String:
	var mount: VehicleEngineMount = mount_of(vehicle)
	var state: VehiclePartsState = VehiclePartsState.of(vehicle)
	if mount == null or state == null or inventory == null:
		return "This car's engine cannot be pulled"
	if not mount.has_engine() or not state.has_engine:
		return "No engine fitted"
	var problem: String = engine_problem(peer_id, vehicle)
	if not problem.is_empty():
		return problem
	var item: EngineDefinition = mount.engine_item
	if item == null:
		return "This car's engine cannot be pulled"
	if inventory.space_for(item) < 1:
		return ERR_INVENTORY_FULL
	var rig: VehiclePartsRig = VehiclePartsRig.of(vehicle)
	if rig != null:
		rig.clear_slots()
	var item_state: Dictionary = {EngineDefinition.STATE_PARTS: state.remove_engine()}
	var specs := vehicle.get("engine_specs") as EngineSpecs
	if specs != null and not specs.resource_path.is_empty():
		item_state[EngineDefinition.STATE_SPECS] = specs.resource_path
	mount.remove_engine()
	if rig != null:
		rig.build_slots()
	inventory.try_add(item, 1, item_state)
	return ""


## Puts the engine held in `inventory_slot` into the empty bay: the car takes
## over its model, specs, sound and part conditions.
func install_engine(peer_id: int, inventory: PlayerInventory, vehicle: Node, inventory_slot: int) -> String:
	var mount: VehicleEngineMount = mount_of(vehicle)
	var state: VehiclePartsState = VehiclePartsState.of(vehicle)
	if mount == null or state == null or inventory == null:
		return "This car takes no other engine"
	var problem: String = engine_problem(peer_id, vehicle)
	if not problem.is_empty():
		return problem
	if mount.has_engine() or state.has_engine:
		return "Pull the old engine first"
	var item := inventory.item_at(inventory_slot) as EngineDefinition
	problem = fit_problem(vehicle, item)
	if not problem.is_empty():
		return problem
	var item_state: Dictionary = inventory.state_at(inventory_slot).duplicate(true)
	inventory.remove(inventory_slot, 1)
	var rig: VehiclePartsRig = VehiclePartsRig.of(vehicle)
	if rig != null:
		rig.clear_slots()
	mount.install_engine(item)
	state.install_engine(item.cylinders, item.diesel, item_state.get(EngineDefinition.STATE_PARTS, {}))
	var specs: EngineSpecs = item.specs_for(item_state)
	if specs != null and vehicle.has_method(&"apply_engine_specs"):
		vehicle.set(&"engine_specs", specs)
		vehicle.call(&"apply_engine_specs")
	_swap_engine_audio(vehicle, item)
	if rig != null:
		rig.build_slots()
	return ""


## Replaces the car's engine sounds with the engine's, where they differ.
func _swap_engine_audio(vehicle: Node, item: EngineDefinition) -> void:
	var sounds: Dictionary = {
		&"engine_audio": item.engine_audio,
		&"acceleration_audio": item.acceleration_audio,
		&"hard_acceleration_audio": item.hard_acceleration_audio,
	}
	for property: StringName in sounds:
		var scene := sounds[property] as PackedScene
		var old := vehicle.get(property) as Node
		if scene == null or old == null or old.scene_file_path == scene.resource_path:
			continue
		var fresh: Node = scene.instantiate()
		var parent: Node = old.get_parent()
		var node_name: StringName = old.name
		parent.remove_child(old)
		old.queue_free()
		fresh.name = node_name
		parent.add_child(fresh)
		vehicle.set(property, fresh)


func describe_engine(interaction: VehicleInteraction, vehicle: Node) -> String:
	var mount: VehicleEngineMount = mount_of(vehicle)
	var problem: String = engine_problem(interaction.get_peer_id(), vehicle)
	var action: String
	if mount != null and mount.has_engine():
		var name: String = mount.engine_item.item_name if mount.engine_item != null else "engine"
		action = "Hold F to pull the %s (%ds)" % [name, roundi(engine_swap_seconds)]
	else:
		var inventory: PlayerInventory = _inventory(interaction)
		var held := inventory.item_at(inventory.selected) as EngineDefinition if inventory != null else null
		if held == null:
			action = "No engine · hold one to install it"
		else:
			var fit: String = fit_problem(vehicle, held)
			action = fit if not fit.is_empty() else "Hold F to install the %s (%ds)" % [held.item_name, roundi(engine_swap_seconds)]
	return action if problem.is_empty() else "%s · %s" % [action, problem]


func engine_hold_problem(interaction: VehicleInteraction, vehicle: Node) -> String:
	var problem: String = engine_problem(interaction.get_peer_id(), vehicle)
	var mount: VehicleEngineMount = mount_of(vehicle)
	if not problem.is_empty() or mount == null or mount.has_engine():
		return problem
	var inventory: PlayerInventory = _inventory(interaction)
	return fit_problem(vehicle, inventory.item_at(inventory.selected) as EngineDefinition if inventory != null else null)


## Finishes a held F on the engine: pulls it, or installs the held one.
func work_on_engine(interaction: VehicleInteraction, vehicle: Node) -> String:
	var inventory: PlayerInventory = _inventory(interaction)
	var mount: VehicleEngineMount = mount_of(vehicle)
	if mount != null and mount.has_engine():
		var name: String = mount.engine_item.item_name if mount.engine_item != null else "engine"
		var problem: String = remove_engine(interaction.get_peer_id(), inventory, vehicle)
		return problem if not problem.is_empty() else "Pulled the %s" % name
	var selected: int = inventory.selected if inventory != null else -1
	var held := inventory.item_at(selected) as EngineDefinition if inventory != null else null
	var result: String = install_engine(interaction.get_peer_id(), inventory, vehicle, selected)
	return result if not result.is_empty() else "Installed the %s" % held.item_name


## Condition of the part in an inventory slot; new parts are 100 %.
static func item_condition(inventory: PlayerInventory, slot: int) -> float:
	return float(inventory.state_at(slot).get("condition", 100.0))


# --- What the player sees ------------------------------------------------------

func describe(interaction: VehicleInteraction, state: VehiclePartsState, slot_id: StringName) -> String:
	var slot: VehiclePartSlot = state.get_slot(slot_id)
	var name: String = slot.get_display_name()
	var problem: String = work_problem(interaction.get_peer_id(), state.vehicle())
	var action: String
	if state.has_part(slot_id):
		action = "Hold F to remove %s (%d%%)" % [name, roundi(state.get_condition(slot_id))]
	else:
		var inventory: PlayerInventory = _inventory(interaction)
		if inventory != null and inventory.item_at(inventory.selected) == slot.item:
			action = "Hold F to install %s (%d%%)" % [name, roundi(item_condition(inventory, inventory.selected))]
		else:
			action = "%s missing · hold one to install it" % name
	return action if problem.is_empty() else "%s · %s" % [action, problem]


func hold_problem(interaction: VehicleInteraction, state: VehiclePartsState, slot_id: StringName) -> String:
	var problem: String = work_problem(interaction.get_peer_id(), state.vehicle())
	if not problem.is_empty() or state.has_part(slot_id):
		return problem
	var inventory: PlayerInventory = _inventory(interaction)
	var slot: VehiclePartSlot = state.get_slot(slot_id)
	if inventory == null or inventory.item_at(inventory.selected) != slot.item:
		return "Hold a %s to install it" % slot.get_display_name()
	return ""


## Finishes a held F on a slot: removes the fitted part or installs the held one.
## Returns the message to show.
func work_on(interaction: VehicleInteraction, state: VehiclePartsState, slot_id: StringName) -> String:
	var inventory: PlayerInventory = _inventory(interaction)
	var name: String = state.get_slot(slot_id).get_display_name()
	if state.has_part(slot_id):
		var condition: float = state.get_condition(slot_id)
		var problem: String = remove_part(interaction.get_peer_id(), inventory, state.vehicle(), slot_id)
		return problem if not problem.is_empty() else "Removed %s (%d%%)" % [name, roundi(condition)]
	var selected: int = inventory.selected if inventory != null else -1
	var problem: String = install_part(interaction.get_peer_id(), inventory, state.vehicle(), slot_id, selected)
	return problem if not problem.is_empty() else "Installed %s (%d%%)" % [name, roundi(state.get_condition(slot_id))]


func _inventory(interaction: VehicleInteraction) -> PlayerInventory:
	var equipment: PlayerEquipment = interaction.get_equipment() if interaction != null else null
	return equipment.inventory if equipment != null else null
