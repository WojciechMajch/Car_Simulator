class_name PlayerEquipment
extends Node

@export var starting_items: Array[ItemDefinition] = [
	preload("res://resources/items/revolver.tres"),
	preload("res://resources/items/jerry_can.tres"),
]
const SLOT_ACTIONS: Array[StringName] = [
	&"inventory_1", &"inventory_2", &"inventory_3", &"inventory_4", &"inventory_5"
]

var inventory := PlayerInventory.new()
var wallet := PlayerWallet.new()
var equipped_item: EquippedItem
var _camera: PlayerCamera
var _active: bool = true
var _primary_requested: bool = false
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
var _money_hud: MoneyHud
var building := false
var _shop_panel: JunkyardShopPanel


func _ready() -> void:
	_camera = get_parent() as PlayerCamera
	_player_controller = _camera.target as PlayerController
	add_child(_audio)
	_build_display()
	for slot: int in mini(inventory.slot_count, starting_items.size()):
		inventory.put(slot, starting_items[slot])
	inventory.selection_changed.connect(_equip_selected)
	inventory.slots_changed.connect(_update_carry_speed)
	_equip_selected()
	_update_carry_speed()


## The heaviest item carried sets the walking speed (an engine slows you down).
func _update_carry_speed() -> void:
	if _player_controller == null:
		return
	var factor: float = 1.0
	for slot: int in inventory.slot_count:
		var item: ItemDefinition = inventory.item_at(slot)
		if item != null:
			factor = minf(factor, item.carry_speed_factor)
	_player_controller.carry_speed_factor = factor


func set_on_foot(value: bool) -> void:
	var changed: bool = _active != value
	_active = value
	if not value:
		close_trunk()
		close_shop()
	_primary_requested = false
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
	if not _active or is_menu_open() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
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
	elif event.is_action_pressed("weapon_fire") and equipped_item != null:
		_primary_requested = true
	elif event.is_action_pressed("weapon_reload") and equipped_item != null:
		equipped_item.secondary_action()
	else:
		return
	get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if _trunk_panel.visible and not is_instance_valid(_open_trunk):
		close_trunk()
	if _shop_panel.visible and not _shop_panel.is_usable():
		close_shop()
	if not _active or equipped_item == null or is_menu_open():
		_primary_requested = false
		return
	equipped_item.tick(delta)
	if _primary_requested:
		equipped_item.primary_action()
		_primary_requested = false


func _process(delta: float) -> void:
	if equipped_item != null and not is_menu_open():
		equipped_item.animate(delta, Input.is_action_pressed("weapon_aim"))
		_camera.aim_weight = equipped_item.aim_weight()
		_view_camera.fov = _camera.fov
		_hud.item_status = equipped_item.status_text()
	else:
		_camera.aim_weight = 0.0
		_hud.item_status = ""
	_hud.aim_weight = _camera.aim_weight
	if _active:
		_hud.queue_redraw()


## The crosshair grows while it is on something usable.
func set_on_target(value: bool) -> void:
	_hud.on_target = value


func _equip_selected() -> void:
	_audio.stop()
	equipped_item = null
	_primary_requested = false
	if is_instance_valid(_equipped):
		if _active and not is_menu_open():
			var outgoing := _equipped
			var holster := outgoing.create_tween()
			holster.tween_property(outgoing, "position:y", outgoing.position.y - 0.52, 0.15)
			holster.tween_callback(outgoing.queue_free)
		else:
			_equipped.queue_free()
		_equipped = null
	var item: ItemDefinition = inventory.item_at(inventory.selected)
	if not _active or item == null or is_menu_open():
		return
	if item.view_scene != null:
		var model: Node = item.view_scene.instantiate()
		_equipped = model as Node3D
		if _equipped == null:
			model.free()
			push_warning("Equipment view scene requires a Node3D root.")
		else:
			_view_camera.add_child(_equipped)
	equipped_item = item.equip(inventory.state_at(inventory.selected), _equipped, _camera, _audio)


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
	inventory.slots_changed.connect(_trunk_panel.queue_redraw)
	_trunk_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_trunk_panel.hide()
	_layer.add_child(_trunk_panel)
	_trunk_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shop_panel = JunkyardShopPanel.new()
	_shop_panel.inventory = inventory
	_shop_panel.wallet = wallet
	_shop_panel.close_requested.connect(close_shop)
	_shop_panel.hide()
	_layer.add_child(_shop_panel)
	_shop_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_money_hud = MoneyHud.new()
	_layer.add_child(_money_hud)
	_money_hud.wallet = wallet
	_fade = ColorRect.new()
	_fade.color = Color(0.04, 0.034, 0.027, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func open_trunk(trunk: VehicleTrunk) -> void:
	if trunk == null or trunk.inventory == null or not _active:
		return
	if is_trunk_open():
		close_trunk()
	close_shop()
	_open_trunk = trunk
	_open_trunk.is_open = true
	_equip_selected()
	if _player_controller != null:
		_player_controller.controls_locked = true
	_trunk_panel.show_trunk(trunk)
	_trunk_panel.show()
	_trunk_panel.queue_redraw()
	_hud.hide()
	_container.hide()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_trunk() -> void:
	if not _trunk_panel.visible:
		return
	if is_instance_valid(_open_trunk):
		_open_trunk.is_open = false
	_open_trunk = null
	if _player_controller != null:
		_player_controller.controls_locked = false
	_trunk_panel.show_trunk(null)
	_trunk_panel.hide()
	if _active:
		_hud.show()
		_container.show()
		_equip_selected()
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func is_trunk_open() -> bool:
	return is_instance_valid(_open_trunk)


## Opens the junkyard counter for `junkyard`, traded with as `trader`.
func open_shop(junkyard: Junkyard, trader: VehicleInteraction) -> void:
	if junkyard == null or not _active:
		return
	close_trunk()
	_shop_panel.open(junkyard, trader)
	_equip_selected()
	if _player_controller != null:
		_player_controller.controls_locked = true
	_hud.hide()
	_container.hide()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_shop() -> void:
	if _shop_panel == null or not _shop_panel.visible:
		return
	_shop_panel.close()
	if _player_controller != null:
		_player_controller.controls_locked = false
	if _active:
		_hud.show()
		_container.show()
		_equip_selected()
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func is_shop_open() -> bool:
	return _shop_panel != null and _shop_panel.visible


## Gate weapon, seat and inventory controls while another interaction owns input.
func is_menu_open() -> bool:
	return building or is_trunk_open() or is_shop_open()


func set_building(value: bool) -> void:
	if building == value:
		return
	building = value
	_container.visible = _active and not value
	_hud.visible = _active and not value
	_equip_selected()
