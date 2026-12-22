class_name ControlsPanel
extends PanelContainer
## Key hints in the bottom-left corner: what the player can do right now, in
## the car or on foot. Keys come from the InputMap, never from this file. An
## action nobody listed here still shows up under its own name.
##
## H folds the panel down to a single line. It starts open the first time the
## player gets into a car and folded afterwards, then keeps the player's choice.

const TOGGLE: StringName = &"toggle_controls"
const REFRESH_SECONDS: float = 0.1
const FLASH_SECONDS: float = 3.0
## Width of the key column: W A S D on foot, two keys in the car.
const KEYS_ON_FOOT: float = 130.0
const KEYS_IN_CAR: float = 76.0
## Changes worth showing even while folded.
const IMPORTANT: Array[StringName] = [&"engine_start_stop", &"tow_vehicle"]
const VEHICLE_ACTIONS: Array[StringName] = [
	&"engine_start_stop", &"accelerate", &"reverse", &"steer_left", &"steer_right", &"handbrake", &"clutch",
	&"shift_up", &"shift_down", &"toggle_acceleration_mode", &"tow_vehicle", &"reset_vehicle",
]
const FOOT_ACTIONS: Array[StringName] = [
	&"walk_forward", &"walk_left", &"walk_backward", &"walk_right", &"foot_run", &"foot_jump", &"trunk_interact",
	&"weapon_fire", &"weapon_aim", &"weapon_reload", &"inventory_1", &"inventory_2", &"inventory_3", &"inventory_4",
	&"inventory_5", &"inventory_previous", &"inventory_next",
]
const SHARED_ACTIONS: Array[StringName] = [&"interact", &"quit_game", TOGGLE]
## An unlisted action starting like this belongs on foot, any other in the car.
const FOOT_PREFIXES: Array[String] = ["walk_", "foot_", "weapon_", "inventory_"]

var interaction: VehicleInteraction
## Where the fold state is kept; empty: not saved (tests must not touch it).
var save_path: String = "" if DisplayServer.get_name() == "headless" else "user://ui.cfg"
var expanded: bool = false

## The first car ride has begun (saved) and still shows the open panel.
var _seen_vehicle: bool = false
var _first_ride: bool = false
var _vehicle: Node3D
var _wait: float = 0.0
var _column := UiKit.box(true, 3)
## What is on screen, to rebuild only when it changes.
var _signature: String = ""
var _texts: Dictionary[StringName, String] = {}
var _flash: Dictionary[StringName, float] = {}
var _lines: Dictionary[StringName, Control] = {}


func _ready() -> void:
	theme_type_variation = &"ChipPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.85
	add_child(_column)
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	var margin: int = get_theme_constant(&"margin", &"UI")
	offset_left = margin
	offset_right = margin
	offset_top = -margin
	offset_bottom = -margin
	var config := ConfigFile.new()
	if not save_path.is_empty() and config.load(save_path) == OK:
		expanded = bool(config.get_value("controls", "expanded", false))
		_seen_vehicle = bool(config.get_value("controls", "seen_vehicle", false))
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(TOGGLE):
		get_viewport().set_input_as_handled()
		_first_ride = false
		_set_expanded(not expanded)


func _process(delta: float) -> void:
	for id: StringName in _flash.keys():
		_flash[id] -= delta
		if _flash[id] <= 0.0:
			_flash.erase(id)
	for id: StringName in _lines:
		_lines[id].self_modulate.a = clampf(_flash.get(id, 0.0) / FLASH_SECONDS, 0.0, 1.0)
	_wait -= delta
	if _wait <= 0.0:
		refresh()


## Reads the situation again and redraws what changed.
func refresh() -> void:
	_wait = REFRESH_SECONDS
	var equipment: PlayerEquipment = interaction.get_equipment()
	visible = equipment == null or not equipment.is_menu_open()
	var vehicle: Node3D = interaction.get_occupied_vehicle()
	var entered: bool = vehicle != _vehicle
	if entered:
		_vehicle = vehicle
		_texts.clear()
		_flash.clear()
		if vehicle == null and _first_ride:
			_first_ride = false
			_set_expanded(false)
		elif vehicle != null and not _seen_vehicle:
			_seen_vehicle = true
			_first_ride = true
			_set_expanded(true)

	var all: Array[Dictionary] = rows()
	var texts: Dictionary[StringName, String] = {}
	for row: Dictionary in all:
		var id: StringName = row["actions"][0]
		texts[id] = row["text"]
		# Getting in or out changes everything: only point out a stopped engine.
		if row["alert"] if entered else _texts.get(id, "") != row["text"]:
			_flash[id] = FLASH_SECONDS
	_texts = texts
	_flash.erase(TOGGLE)

	var shown: Array[Dictionary] = all.filter(func(row: Dictionary) -> bool:
		var id: StringName = row["actions"][0]
		return expanded or id == TOGGLE or (_flash.has(id) and IMPORTANT.has(id)))
	var signature: String = str(shown)
	if signature != _signature:
		_signature = signature
		_rebuild(shown)


## Everything possible right now: {"actions", "keys", "text", "alert"}.
func rows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if interaction.get_occupied_vehicle() != null:
		_vehicle_rows(result)
	else:
		_foot_rows(result)
	_add(result, [&"quit_game"], "Quit game")
	_add(result, [TOGGLE], "Hide controls" if expanded else "Controls")
	return result


func _vehicle_rows(result: Array[Dictionary]) -> void:
	var car: Node3D = interaction.get_occupied_vehicle()
	var drivetrain := car.get("drivetrain") as Drivetrain
	if drivetrain != null and not (car.has_method(&"is_destroyed") and car.call(&"is_destroyed")):
		var running: bool = drivetrain.is_engine_running()
		var backwards: bool = drivetrain.is_reverse_selected()
		_add(result, [&"engine_start_stop"], "Stop engine" if running else "Start engine", not running)
		if running:
			_add(result, [&"accelerate", &"reverse"], "Brake / reverse" if backwards else "Throttle / brake")
		else:
			_add(result, [&"accelerate" if backwards else &"reverse"], "Brake")
		_add(result, [&"steer_left", &"steer_right"], "Steer")
		_add(result, [&"handbrake"], "Handbrake")
		# Every car has a manual gearbox so far; one without gears to pick has no transmission.
		if drivetrain.transmission != null:
			_add(result, [&"clutch"], "Clutch, hold to shift")
			_add(result, [&"shift_up", &"shift_down"], "Shift up / down")
		_add(result, [&"toggle_acceleration_mode"],
			"Hard acceleration" if drivetrain.is_light_acceleration() else "Light acceleration")
		# Untyped on purpose: naming VehicleAttachments here closes a load cycle
		# through ConstructionSite's preloaded items, and no item script compiles.
		var rig: Node = car.get_node_or_null(^"Attachments")
		if rig != null and rig.call(&"has_weapons"):
			_add(result, [&"weapon_fire"], "Fire")
			if rig.call(&"has_both_weapons"):
				_add(result, [&"inventory_previous", &"inventory_next"], "Switch weapon")
		if interaction.get_towed_vehicle() != null:
			_add(result, [&"tow_vehicle"], "Detach tow bar")
		elif interaction.prompt_label.offers("T"):
			_add(result, [&"tow_vehicle"], "Tow vehicle")
		_add(result, [&"reset_vehicle"], "Reset car")
	_add_unlisted(result, false)
	if interaction.get_occupied_seat().get_speed_kmh() <= interaction.max_exit_speed_kmh:
		_add(result, [&"interact"], "Exit vehicle")


func _foot_rows(result: Array[Dictionary]) -> void:
	_add(result, [&"walk_forward", &"walk_left", &"walk_backward", &"walk_right"], "Move")
	_add(result, [&"foot_run"], "Run")
	_add(result, [&"foot_jump"], "Jump")
	if interaction.prompt_label.offers("F"):
		_add(result, [&"interact"], "Interact")
	if interaction.prompt_label.offers("E") or interaction.prompt_label.offers("Shift + E"):
		_add(result, [&"trunk_interact"], "Open / use")
	var equipment: PlayerEquipment = interaction.get_equipment()
	if equipment != null:
		var gun := equipment.equipped_item as RevolverController
		if gun != null:
			_add(result, [&"weapon_fire"], "Fire")
			_add(result, [&"weapon_aim"], "Aim")
			if gun.rounds() < gun.definition.capacity:
				_add(result, [&"weapon_reload"], "Reload")
		_add(result, PlayerEquipment.SLOT_ACTIONS, "Hotbar")
		_add(result, [&"inventory_previous", &"inventory_next"], "Next / previous item")
	_add_unlisted(result, true)


## Actions other branches add to the InputMap show up without touching this file.
## shortcut: always shown under their action name, list them above to add a condition.
func _add_unlisted(result: Array[Dictionary], on_foot: bool) -> void:
	for action: StringName in InputMap.get_actions():
		var name: String = action
		if (name.begins_with("ui_") or name.contains("/") or name.contains(".") or VEHICLE_ACTIONS.has(action)
				or FOOT_ACTIONS.has(action) or SHARED_ACTIONS.has(action)):
			continue
		if FOOT_PREFIXES.any(func(prefix: String) -> bool: return name.begins_with(prefix)) == on_foot:
			_add(result, [action], name.capitalize())


func _add(result: Array[Dictionary], actions: Array[StringName], text: String, alert: bool = false) -> void:
	var keys: PackedStringArray = []
	for action: StringName in actions:
		var key: String = UiKit.key_name(action)
		if not key.is_empty() and not keys.has(key):
			keys.append(key)
	if keys.size() > 4:
		keys = [keys[0], "–", keys[-1]]
	if not keys.is_empty():
		result.append({"actions": actions, "keys": keys, "text": text, "alert": alert})


func _rebuild(shown: Array[Dictionary]) -> void:
	_lines.clear()
	for child: Node in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	for row: Dictionary in shown:
		var frame := UiKit.panel(&"SlotTargetPanel")
		frame.self_modulate.a = 0.0
		var line := UiKit.box(false, 4)
		var keys := UiKit.box(false, 3)
		if expanded:
			keys.custom_minimum_size.x = KEYS_ON_FOOT if _vehicle == null else KEYS_IN_CAR
		for key: String in row["keys"]:
			keys.add_child(UiKit.label(key, &"HintLabel") if key == "–" else UiKit.keycap(key))
		line.add_child(keys)
		line.add_child(UiKit.label(row["text"], &"HintLabel"))
		frame.add_child(line)
		_column.add_child(frame)
		_lines[row["actions"][0]] = frame


func _set_expanded(value: bool) -> void:
	expanded = value
	if not save_path.is_empty():
		var config := ConfigFile.new()
		config.set_value("controls", "expanded", expanded)
		config.set_value("controls", "seen_vehicle", _seen_vehicle)
		if config.save(save_path) != OK:
			push_warning("ControlsPanel: could not save %s." % save_path)
	_wait = 0.0
