extends SceneTree
## Photographs the real HUD in the running game for every supported resolution:
## docs/art/ui/phase1_<foot|car>_<W>x<H>.png. Needs a display:
## godot --path . --fixed-fps 60 -s tools/render_hud.gd

const OUT := "res://docs/art/ui/phase1_%s_%dx%d.png"
const BASE := Vector2i(1152, 648)
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]


func _initialize() -> void:
	run.call_deferred()


func frames(count: int) -> void:
	for i in count:
		await process_frame


func run() -> void:
	# A viewport of its own: the window manager may refuse the larger sizes.
	var view := SubViewport.new()
	view.size = SIZES[1]
	view.size_2d_override = BASE
	view.size_2d_override_stretch = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_4X
	root.add_child(view)
	var scene := (load("res://island.tscn") as PackedScene).instantiate()
	(scene.get_node(^"Construction") as Construction).persistence = false
	view.add_child(scene)
	var interaction := scene.get_node(^"VehicleInteraction") as VehicleInteraction
	var panel: ControlsPanel = interaction.controls_panel
	panel.save_path = ""
	panel._seen_vehicle = false
	panel.expanded = true
	var kit: PlayerEquipment = interaction.get_equipment()
	var car := scene.get_node(^"Car") as RigidBody3D
	var camera := scene.get_node(^"PlayerCamera") as PlayerCamera
	var player := scene.get_node(^"Player") as PlayerController
	await frames(40)

	# --- On foot: pulling a part out of the open engine bay ------------------------
	kit.inventory.put(1, load("res://resources/items/parts/radiator.tres"))
	kit.inventory.state_at(1)["condition"] = 64.0
	kit.inventory.put(2, load("res://resources/items/metal_scrap.tres"), 24)
	kit.inventory.put(3, load("res://resources/items/parts/battery.tres"))
	kit.inventory.state_at(3)["condition"] = 8.0
	kit.inventory.select(3)
	var parked := scene.get_node(^"CrawfordHomestead") as RigidBody3D
	var hood: VehicleHood
	for node: Node in get_nodes_in_group(VehicleHood.GROUP):
		if node.get_parent() == parked:
			hood = node
	player.teleport_to(hood.global_position + (hood.global_position - parked.global_position).slide(Vector3.UP).normalized() * 1.3 + Vector3.DOWN * 0.7)
	if not hood.is_open:
		hood.toggle()
	await frames(60)
	var rig := VehiclePartsRig.of(parked)
	player.set_physics_process(false)
	var target: Node3D
	for node: Node in rig.find_children("*", "VehiclePartTarget", true, false):
		camera.set_process(false)
		camera.look_at((node as Node3D).global_position)
		await physics_frame
		await physics_frame
		if interaction._offered_hold == node:
			target = node
			break
	print("aiming at ", target, " prompt: ", interaction.prompt_label.text)
	Input.action_press(&"interact")
	interaction._interact_on_foot()
	interaction._hold_duration = 1000.0
	interaction._hold_seconds = 620.0
	await _shoot(view, "foot", interaction, func() -> void:
		interaction.show_message("Found: 3 Metal Scrap")
		interaction.show_message("Inventory full")
		interaction.show_message("Not enough money")
		kit.wallet.add(245))
	Input.action_release(&"interact")

	# --- In the car, first ride, low on fuel -------------------------------------
	hood.toggle()
	interaction._enter(car.get_node(^"DriverSeat") as DriverSeat)
	(car.get("drivetrain") as Drivetrain).engine.set_running(true)
	var tank := car.get_node(^"FuelTank") as VehicleFuel
	tank.fuel_liters = tank.capacity_liters * 0.12
	await frames(60)
	await _shoot(view, "car", interaction, func() -> void:
		VehiclePartsState.of(car).temperature = VehiclePartsState.HOT_TEMP + 12.0
		(car.get("drivetrain") as Drivetrain).toggle_acceleration_mode()
		interaction.show_message("Vehicle must be stationary")
		kit.wallet.try_spend(500))
	print("render_hud: done")
	quit()


func _shoot(view: SubViewport, page: String, interaction: VehicleInteraction, before: Callable) -> void:
	for size: Vector2i in SIZES:
		view.size = size
		await frames(130)
		before.call()
		await frames(20)
		await RenderingServer.frame_post_draw
		var image: Image = view.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.save_png(ProjectSettings.globalize_path(OUT % [page, size.x, size.y]))
