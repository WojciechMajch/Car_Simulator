class_name PlayerEquipment
extends Node

const STARTER: ItemDefinition = preload("res://resources/items/revolver.tres")
const STARTER_JERRY_CAN: JerryCanDefinition = preload("res://resources/items/jerry_can.tres")
const SLOT_ACTIONS: Array[StringName] = [
	&"inventory_1", &"inventory_2", &"inventory_3", &"inventory_4", &"inventory_5"
]

var inventory := PlayerInventory.new()
var weapon: RevolverController
var _camera: PlayerCamera
var _active: bool = true
var _fire_requested: bool = false
var _layer: CanvasLayer
var _container: SubViewportContainer
var _view_camera: Camera3D
var _hud: EquipmentHud
var _fade: ColorRect
var _transition: Tween
var _equipped: Node3D
var _audio := AudioStreamPlayer.new()
var _trunk_panel: TrunkInventoryPanel
var _open_trunk: VehicleTrunk
var _player_controller: PlayerController


func _ready() -> void:
	_camera = get_parent() as PlayerCamera
	_player_controller = _camera.target as PlayerController
	add_child(_audio)
	_build_display()
	inventory.put(0, STARTER)
	inventory.put(1, STARTER_JERRY_CAN)
	inventory.selection_changed.connect(_equip_selected)
	_equip_selected()


func set_on_foot(value: bool) -> void:
	var changed: bool = _active != value
	_active = value
	_fire_requested = false
	_camera.aim_weight = 0.0
	_container.visible = value
	_hud.visible = value
	if changed:
		_equip_selected()
		if not value:
			for model: Node in _view_camera.get_children():
				if model is Node3D:
					model.hide()
					model.queue_free()
		if _transition != null:
			_transition.kill()
		_fade.color.a = 0.58
		_transition = create_tween()
		_transition.tween_property(_fade, "color:a", 0.0, 0.20)


func _unhandled_input(event: InputEvent) -> void:
	if _open_trunk != null:
		if event.is_action_pressed("trunk_interact"):
			close_trunk()
		get_viewport().set_input_as_handled()
		return
	if not _active or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	for i in SLOT_ACTIONS.size():
		if event.is_action_pressed(SLOT_ACTIONS[i]):
			inventory.select(i)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("inventory_previous"):
		inventory.select(inventory.selected - 1)
	elif event.is_action_pressed("inventory_next"):
		inventory.select(inventory.selected + 1)
	elif event.is_action_pressed("weapon_fire") and weapon != null:
		_fire_requested = true
	elif event.is_action_pressed("weapon_reload") and weapon != null:
		weapon.reload()
	else:
		return
	get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not _active or weapon == null:
		_fire_requested = false
		return
	weapon.tick(delta)
	if _fire_requested:
		weapon.fire()
		_fire_requested = false


func _process(delta: float) -> void:
	if weapon != null:
		weapon.animate(delta, Input.is_action_pressed("weapon_aim"))
		_camera.aim_weight = weapon.aim
		_view_camera.fov = _camera.fov
		_hud.rounds = weapon.rounds()
		_hud.capacity = weapon.definition.capacity
	else:
		_camera.aim_weight = 0.0
		_hud.rounds = -1
	if _active:
		_hud.queue_redraw()


func _equip_selected() -> void:
	_audio.stop()
	weapon = null  # Cancel any pending animation. Committed rounds live in the slot.
	_fire_requested = false
	if is_instance_valid(_equipped):
		if _active:
			var outgoing := _equipped
			var holster := outgoing.create_tween()
			holster.tween_property(outgoing, "position:y", outgoing.position.y - 0.52, 0.15)
			holster.tween_callback(outgoing.queue_free)
		else:
			_equipped.queue_free()
		_equipped = null
	var item: ItemDefinition = inventory.items[inventory.selected]
	if not _active or item == null or item.view_scene == null:
		return
	var model: Node = item.view_scene.instantiate()
	_equipped = model as Node3D
	if _equipped == null:
		model.free()
		push_warning("Equipment view scene requires a Node3D root.")
		return
	_view_camera.add_child(_equipped)
	if item is JerryCanDefinition and _equipped.has_method("set_fuel_liters"):
		_equipped.call(
			"set_fuel_liters",
			float(inventory.states[inventory.selected].get("fuel_liters", 0.0)),
			(item as JerryCanDefinition).capacity_liters
		)
	if item is RevolverDefinition and _equipped is RevolverView:
		weapon = RevolverController.new()
		weapon.configure(item, inventory.states[inventory.selected], _equipped, _camera, _audio)


func transfer_fuel_to(target: Node, amount_liters: float) -> float:
	if target == null:
		return 0.0
	var item: ItemDefinition = inventory.items[inventory.selected]
	if not item is JerryCanDefinition:
		return 0.0
	var can: JerryCanDefinition = item as JerryCanDefinition
	var state: Dictionary = inventory.states[inventory.selected]
	var current: float = clampf(float(state.get("fuel_liters", 0.0)), 0.0, can.capacity_liters)
	var moved: float = 0.0
	var next_fuel: float = current
	if target is FuelCache:
		if not target.has_method("take_fuel"):
			return 0.0
		var room: float = can.capacity_liters - current
		if room > 0.0:
			moved = float(target.call("take_fuel", minf(room, amount_liters)))
		next_fuel += moved
	else:
		if not target.has_method("accept_fuel"):
			return 0.0
		if current <= 0.0:
			return 0.0
		moved = float(target.call("accept_fuel", minf(current, amount_liters)))
		next_fuel -= moved
	if moved <= 0.0:
		return 0.0
	state["fuel_liters"] = next_fuel
	inventory.states[inventory.selected] = state
	if is_instance_valid(_equipped) and _equipped.has_method("set_fuel_liters"):
		_equipped.call("set_fuel_liters", next_fuel, can.capacity_liters)
	return moved


func has_selected_jerry_can() -> bool:
	return inventory.items[inventory.selected] is JerryCanDefinition


func selected_jerry_can_fuel_liters() -> float:
	if not has_selected_jerry_can():
		return 0.0
	return float(inventory.states[inventory.selected].get("fuel_liters", 0.0))


func selected_jerry_can_has_room() -> bool:
	var item: ItemDefinition = inventory.items[inventory.selected]
	if not item is JerryCanDefinition:
		return false
	return selected_jerry_can_fuel_liters() < (item as JerryCanDefinition).capacity_liters


func _build_display() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 2
	add_child(_layer)
	_container = SubViewportContainer.new()
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_container.stretch = true
	_layer.add_child(_container)
	_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_container.add_child(viewport)
	_view_camera = Camera3D.new()
	_view_camera.near = 0.025
	viewport.add_child(_view_camera)
	_view_camera.make_current()

	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.79, 0.85, 0.92)
	environment.ambient_light_energy = 0.72
	_view_camera.environment = environment
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, -32, 0)
	key.light_color = Color(1.0, 0.87, 0.71)
	key.light_energy = 1.3
	viewport.add_child(key)

	_hud = EquipmentHud.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.inventory = inventory
	_layer.add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_trunk_panel = TrunkInventoryPanel.new()
	_trunk_panel.player_inventory = inventory
	_trunk_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_trunk_panel.hide()
	_layer.add_child(_trunk_panel)
	_trunk_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade = ColorRect.new()
	_fade.color = Color(0.04, 0.034, 0.027, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func open_trunk(trunk: VehicleTrunk) -> void:
	if trunk == null or trunk.inventory == null or not _active:
		return
	if _open_trunk != null:
		close_trunk()
	_open_trunk = trunk
	_open_trunk.is_open = true
	if _player_controller != null:
		_player_controller.controls_locked = true
	_trunk_panel.trunk = trunk
	_trunk_panel.show()
	_trunk_panel.queue_redraw()
	_hud.hide()
	_container.hide()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_trunk() -> void:
	if _open_trunk == null:
		return
	_open_trunk.is_open = false
	_open_trunk = null
	if _player_controller != null:
		_player_controller.controls_locked = false
	_trunk_panel.trunk = null
	_trunk_panel.hide()
	if _active:
		_hud.show()
		_container.show()
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func toggle_trunk(trunk: VehicleTrunk) -> void:
	if _open_trunk != null:
		close_trunk()
	else:
		open_trunk(trunk)


func is_trunk_open() -> bool:
	return _open_trunk != null
