extends SceneTree
## Run with godot --headless --path . --fixed-fps 60 -s tools/test_hud.gd
##
## HUD: key hints on foot and in the car (from the InputMap), H, first ride and
## saved state, prompt texts laid out as keycaps, toasts, and that nothing
## overlaps. Single player only.

const SAVE := "user://test_hud.cfg"

var failures: int = 0
var checks: int = 0
var interaction: VehicleInteraction
var panel: ControlsPanel


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", what)


func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


func actions() -> Array:
	var found: Array = []
	for row: Dictionary in panel.rows():
		found.append_array(row["actions"])
	return found


func row_of(action: StringName) -> Dictionary:
	for row: Dictionary in panel.rows():
		if row["actions"].has(action):
			return row
	return {}


func press(action: StringName) -> void:
	for down: bool in [true, false]:
		var event: InputEvent = InputMap.action_get_events(action)[0].duplicate()
		event.pressed = down
		root.push_input(event)
	await frames(2)


func run() -> void:
	_test_parse()
	var scene := (load("res://island.tscn") as PackedScene).instantiate()
	(scene.get_node(^"Construction") as Construction).persistence = false
	root.add_child(scene)
	current_scene = scene
	interaction = scene.get_node(^"VehicleInteraction") as VehicleInteraction
	panel = interaction.controls_panel
	DirAccess.remove_absolute(SAVE)
	panel.save_path = SAVE
	await frames(30)

	# --- On foot ---------------------------------------------------------------
	check(not panel.expanded, "folded before the first ride")
	for action: StringName in [&"walk_forward", &"walk_left", &"foot_run", &"inventory_1"]:
		check(actions().has(action), "%s listed on foot" % action)
	for action: StringName in ControlsPanel.VEHICLE_ACTIONS:
		check(not actions().has(action), "%s not listed on foot" % action)
	check(row_of(&"inventory_1")["keys"] == PackedStringArray(["1", "–", "5"]), "hotbar keys shortened to a range")
	await press(ControlsPanel.TOGGLE)
	check(panel.expanded and panel._lines.has(&"walk_forward"), "H unfolds the panel")
	await press(ControlsPanel.TOGGLE)
	check(not panel.expanded and not panel._lines.has(&"walk_forward"), "H folds it again")

	# --- In the car ------------------------------------------------------------
	var car := scene.get_node(^"Car") as RigidBody3D
	var drivetrain := car.get("drivetrain") as Drivetrain
	interaction._enter(car.get_node(^"DriverSeat") as DriverSeat)
	await frames(10)
	check(panel.expanded, "open on the first ride")
	check(row_of(&"engine_start_stop")["text"] == "Start engine", "engine off: start offered")
	check(panel._flash.has(&"engine_start_stop"), "engine off: start lights up")
	check(not actions().has(&"accelerate"), "no throttle with the engine off")
	drivetrain.engine.set_running(true)
	await frames(10)
	check(row_of(&"engine_start_stop")["text"] == "Stop engine", "engine on: stop offered")
	for action: StringName in [&"accelerate", &"reverse", &"handbrake", &"clutch", &"shift_up", &"shift_down"]:
		check(actions().has(action), "%s listed in the car" % action)
		check(row_of(action).get("keys", []).has(UiKit.key_name(action)), "%s shows its key" % action)
	for action: StringName in [&"steer_left", &"toggle_acceleration_mode", &"reset_vehicle", &"quit_game"]:
		check(not actions().has(action), "%s left out, only the essentials" % action)
	check(not actions().has(&"tow_vehicle"), "towing only with a car in reach")
	check(actions().has(&"interact"), "standing still: exit offered")
	check(not actions().has(&"walk_forward"), "no walking in the car")
	_test_layout(scene)

	# --- Keys come from the InputMap ---------------------------------------------
	var old: Array[InputEvent] = InputMap.action_get_events(&"handbrake")
	var other := InputEventKey.new()
	other.physical_keycode = KEY_P
	InputMap.action_erase_events(&"handbrake")
	InputMap.action_add_event(&"handbrake", other)
	check(row_of(&"handbrake")["keys"] == PackedStringArray(["P"]), "a rebound key is shown")
	InputMap.action_erase_events(&"handbrake")
	InputMap.action_add_event(&"handbrake", old[0])
	InputMap.add_action(&"trailer_detach")
	InputMap.action_add_event(&"trailer_detach", other)
	check(row_of(&"trailer_detach").get("text") == "Trailer Detach", "an action from another branch shows up")
	InputMap.erase_action(&"trailer_detach")

	# --- After the first ride ------------------------------------------------------
	interaction._try_exit()
	await frames(10)
	check(interaction.get_occupied_seat() == null and not panel.expanded, "folded after the first ride")
	interaction._enter(car.get_node(^"DriverSeat") as DriverSeat)
	await frames(10)
	check(not panel.expanded, "stays folded on the next ride")
	drivetrain.engine.set_running(false)
	await frames(10)
	check(panel._lines.has(&"engine_start_stop"), "folded: a stopped engine still lights up")
	await press(ControlsPanel.TOGGLE)
	var again := ControlsPanel.new()
	again.interaction = interaction
	again.save_path = SAVE
	root.add_child(again)
	check(again.expanded and again._seen_vehicle, "the choice is remembered")
	again.free()
	DirAccess.remove_absolute(SAVE)

	# --- Toasts and money ------------------------------------------------------------
	var toasts: MessageToasts = interaction.message_label
	for message: String in ["Inventory full", "Not enough money", "Inventory full"]:
		interaction.show_message(message)
	check(toasts._stack.get_child_count() == 2, "toasts stack, a repeated one does not")
	check(toasts.text == "Inventory full", "latest message kept for game code")
	var money: MoneyHud = interaction.get_equipment()._money_hud
	interaction.get_equipment().wallet.add(245)
	check(money._change_label.text == "+$245", "gain shown")
	interaction.get_equipment().wallet.try_spend(500)
	check(money._change_label.text == "-$500", "loss shown")
	await frames(200)
	check(toasts._stack.get_child_count() == 0 and toasts.text.is_empty(), "toasts leave again")

	print("HUD test: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_parse() -> void:
	var rows: Array[Array] = InteractionPrompt.parse("Hold F to remove Radiator (68%) · Not your car    ·    Shift + E for trunk    ·    [E] Talk")
	check(rows.size() == 3, "one row per prompt")
	check(rows[0][0] == {"key": "F", "hold": true, "action": "Remove Radiator", "detail": "68%  ·  Not your car"}, "hold prompt")
	check(rows[1][0]["key"] == "Shift + E" and rows[1][0]["action"] == "Trunk", "key combination")
	check(rows[2][0]["key"] == "E" and rows[2][0]["action"] == "Talk", "bracketed key")
	rows = InteractionPrompt.parse("Wall   ·   3 / 10 Metal Scrap   ·   Carrying 4\nHold E  Deliver    X  Cancel and refund")
	check(rows[0].size() == 1 and rows[0][0]["key"] == "" and rows[0][0]["action"].contains("Carrying 4"), "plain line")
	check(rows[1].size() == 2 and rows[1][0]["hold"] and rows[1][1]["key"] == "X", "two keys in one row")
	check(InteractionPrompt.parse("Wreck · Already searched")[0][0]["key"] == "", "no key, no keycap")
	check(MessageToasts.kind_of("Not enough money") == "error" and MessageToasts.kind_of("Inventory full") == "warning"
		and MessageToasts.kind_of("Bought a Radiator") == "info", "message kinds")


func _test_layout(scene: Node) -> void:
	var cluster := scene.get_node(^"Dashboard/Instruments") as InstrumentCluster
	var shown := Rect2((cluster.size.x - InstrumentCluster.PANEL_SIZE.x * cluster.size.y / InstrumentCluster.PANEL_SIZE.y) * 0.5,
		cluster.position.y, InstrumentCluster.PANEL_SIZE.x * cluster.size.y / InstrumentCluster.PANEL_SIZE.y, cluster.size.y)
	var screen := Rect2(Vector2.ZERO, cluster.get_viewport_rect().size)
	check(screen.encloses(panel.get_rect()), "controls inside the screen %s" % panel.get_rect())
	check(not panel.get_rect().intersects(shown), "controls clear of the instruments")
	var hotbar: float = 64.0 * 5 + 8.0 * 4
	check(panel.get_rect().end.x < (screen.size.x - hotbar) * 0.5, "controls clear of the hotbar")
	check(InteractionPrompt.BELOW_CROSSHAIR + InteractionPrompt.RING * 3 + 60 < screen.size.y * 0.5 - 86, "three prompts clear of the hotbar")
