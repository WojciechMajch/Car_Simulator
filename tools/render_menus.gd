extends SceneTree
## Photographs the real menus in the running game for every supported
## resolution: docs/art/ui/phase2_<page>_<W>x<H>.png. Needs a display:
## godot --path . --fixed-fps 60 -s tools/render_menus.gd
## Tooltips are left out: a SubViewport places them wrongly, the game window does not.

const OUT := "res://docs/art/ui/phase2_%s_%dx%d.png"
const BASE := Vector2i(1152, 648)
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const ITEMS := "res://resources/items/"

var view: SubViewport


func _initialize() -> void:
	run.call_deferred()


func frames(count: int) -> void:
	for i in count:
		await process_frame


func run() -> void:
	view = SubViewport.new()
	view.size = SIZES[1]
	view.size_2d_override = BASE
	view.size_2d_override_stretch = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.gui_embed_subwindows = true
	root.add_child(view)
	var scene := (load("res://island.tscn") as PackedScene).instantiate()
	(scene.get_node(^"Construction") as Construction).persistence = false
	view.add_child(scene)
	var interaction := scene.get_node(^"VehicleInteraction") as VehicleInteraction
	interaction.controls_panel.save_path = ""
	var kit: PlayerEquipment = interaction.get_equipment()
	var player := scene.get_node(^"Player") as PlayerController
	await frames(30)
	var bag: PlayerInventory = kit.inventory
	bag.put(1, load(ITEMS + "parts/radiator.tres"))
	bag.state_at(1)["condition"] = 64.0
	bag.put(2, load(ITEMS + "metal_scrap.tres"), 14)
	bag.put(3, load(ITEMS + "parts/battery.tres"))
	bag.state_at(3)["condition"] = 8.0
	bag.put(4, load(ITEMS + "engines/engine_v6.tres"))

	# --- Trunk: dragging ---------------------------------------------
	var trunk := get_first_node_in_group(VehicleTrunk.GROUP) as VehicleTrunk
	trunk.inventory.put(0, load(ITEMS + "jerry_can.tres"))
	trunk.inventory.put(1, load(ITEMS + "metal_scrap.tres"), 9)
	trunk.inventory.put(2, load(ITEMS + "parts/spark_plug.tres"), 4)
	kit.open_trunk(trunk)
	var panel: TrunkInventoryPanel = kit._trunk_panel
	await frames(20)
	_mouse(panel.slot_rect(false, 2).get_center(), true)
	_mouse(panel.slot_rect(true, 4).get_center() + Vector2(8, 6))
	await _shoot("trunk")
	_mouse(panel.slot_rect(false, 2).get_center(), false, true)
	kit.close_trunk()

	# --- Shop ----------------------------------------------------------------------------
	var yard: Junkyard = (scene.get_node(^"IslandWorld") as IslandWorld).junkyards[0]
	player.teleport_to(yard.get_node(^"Counter").global_position + Vector3(1.2, 0.3, 0.0))
	await frames(30)
	kit.open_shop(yard, interaction)
	var shop: JunkyardShopPanel = kit._shop_panel
	await frames(20)
	await _shoot("shop_buy")
	shop._tabs.current_tab = 1
	await frames(10)
	await _shoot("shop_sell")
	shop.request_sell(load(ITEMS + "metal_scrap.tres"), 8)
	await _shoot("shop_confirm")
	kit.close_shop()

	# --- Workshop and construction ----------------------------------------------------------
	var building := scene.get_node(^"Construction") as Construction
	building.set_physics_process(false)
	building.panel.garage(scene.get_node(^"CrawfordHomestead") as Node3D, "")
	await frames(20)
	await _shoot("workshop")
	building.panel.catalog(bag)
	await _shoot("construction")
	print("render_menus: done")
	quit()


func _mouse(at: Vector2, press: bool = false, release: bool = false) -> void:
	var event: InputEventMouse = InputEventMouseButton.new() if press or release else InputEventMouseMotion.new()
	# Input arrives in window pixels, the panels think in canvas units.
	event.position = at * (Vector2(view.size) / Vector2(BASE))
	if event is InputEventMouseButton:
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = press
	view.push_input(event)


func _shoot(page: String) -> void:
	for size: Vector2i in SIZES:
		view.size = size
		await frames(6)
		await RenderingServer.frame_post_draw
		var image: Image = view.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.save_png(ProjectSettings.globalize_path(OUT % [page, size.x, size.y]))
	view.size = SIZES[1]
	await frames(3)
