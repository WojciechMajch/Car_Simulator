extends SceneTree
## godot --headless --fixed-fps 60 -s tools/test_construction.gd
const Piece = ConstructionSite.Piece
const SCRAP = ConstructionSite.SCRAP
const BASE := Vector3(300, 450, 300)
var builder: Construction
var bag: PlayerInventory
var checks := 0
var faults := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		faults += 1
		print("FAIL ", label)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func site_at(kind: int, pos: Vector3, finish := true) -> ConstructionSite:
	var site := ConstructionSite.new()
	site.setup(kind)
	builder.add_child(site)
	check(builder.placement.terrain(site, pos, 0), "place " + ConstructionSite.NAMES[kind])
	site.reserve()
	if finish:
		var supplies := PlayerInventory.new()
		supplies.try_add(SCRAP, ConstructionSite.COST[kind])
		for i in ConstructionSite.COST[kind]:
			check(site.contribute(supplies).is_empty(), "deliver %s %d" % [kind, i])
		check(site.complete() and supplies.count_of(SCRAP) == 0, "paid in full")
	return site


func run() -> void:
	var scene := (load("res://island.tscn") as PackedScene).instantiate()
	builder = scene.get_node("Construction")
	builder.persistence = false
	root.add_child(scene)
	current_scene = scene
	builder.save_path = "user://construction_test_%d.bin" % OS.get_process_id()
	bag = builder.bag
	check(bag.slot_count == 5 and bag.count_of(SCRAP) == 40, "two starter stacks")
	var garage := scene.get_node("IslandWorld/StarterWorkshop") as ConstructionSite
	check(garage.complete() and garage.kind == Piece.SHOP and garage.is_in_group(&"construction_sites"), "starter garage")
	for slot in bag.slot_count:
		if bag.item_at(slot) == SCRAP:
			bag.put(slot, null)
	await frames(12)
	check(not builder.placement.scenery.is_empty(), "scenery index")
	if not builder.placement.scenery.is_empty():
		var rock: Vector4 = builder.placement.scenery.values()[0][0]
		var pose := Transform3D(Basis.IDENTITY, Vector3(rock.x, rock.y, rock.z))
		check(not builder.placement.scenery_clear(pose, Vector3.ONE), "scenery exclusion")
	var original := builder.player.global_position
	var field := ConstructionSite.new()
	field.setup(Piece.BENCH)
	builder.add_child(field)
	var real_ground := false
	for i in 12:
		var at := original + Vector3(4, 0, i)
		if builder.placement.terrain(field, at, 0):
			real_ground = true
			break
	check(real_ground, "island terrain")
	var yard := get_nodes_in_group(Junkyard.GROUP)[0] as Node3D
	check(not builder.placement.terrain(field, yard.global_position, 0), "protect yard")
	field.free()
	# Controlled elevated pad isolates slope and clearance checks from world clutter.
	var pad := StaticBody3D.new()
	pad.set_meta(TireSurface.SURFACE_KEY, TireSurface.Kind.DIRT)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(90, 1, 90)
	shape.shape = box
	pad.add_child(shape)
	scene.add_child(pad)
	pad.global_position = BASE - Vector3.UP * 0.5
	builder.player.teleport_to(BASE + Vector3(0, 0.1, 3))
	builder.camera.set_process(false)
	builder.camera.global_position = BASE + Vector3(0, 1.6, 3)
	builder.camera.look_at(BASE)
	await frames(5)
	key(KEY_B)
	check(builder.panel.is_open and builder.panel.rows.get_child_count() == 5, "B opens five plans")
	for button in builder.panel.rows.get_children():
		check(button.icon != null, "catalog icon")
	key(KEY_B)
	check(not builder.panel.is_open, "B closes")
	key(KEY_B)
	builder.panel.rows.get_child(Piece.BENCH).pressed.emit()
	await frames(3)
	check(builder.valid, "green preview")
	var angle := builder.yaw
	key(KEY_R)
	check(not is_equal_approx(angle, builder.yaw), "rotate right")
	key(KEY_Q)
	check(is_equal_approx(angle, builder.yaw), "rotate left")
	key(KEY_ESCAPE)
	check(builder.preview == null and not builder.equipment.building, "cancel preview")
	builder.begin(Piece.BENCH)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click)
	await frames(4)
	var bench := builder.aimed()
	check(bench != null and bench.paid == 0, "free placement")
	if not bench:
		quit(1)
		return
	bag.try_add(SCRAP, 2)
	var use := InputEventKey.new()
	use.physical_keycode = KEY_E
	use.pressed = true
	Input.parse_input_event(use)
	await frames(26)
	check(bench.paid == 1 and bag.count_of(SCRAP) == 1, "timed first contribution")
	await frames(40)
	use.pressed = false
	Input.parse_input_event(use)

	check(bench.paid == 2 and bag.count_of(SCRAP) == 0, "partial delivery")
	var part := site_at(Piece.WALL, BASE + Vector3(6, 0, 0), false)
	bag.try_add(SCRAP, 4)
	part.contribute(bag)
	var packed := PlayerInventory.new()
	packed.try_add(SCRAP, 100)
	check(not part.cancel(packed).is_empty() and part.paid == 1, "full inventory keeps plan")
	check(part.cancel(bag).is_empty() and not part.cancel(bag).is_empty() and bag.count_of(SCRAP) == 4, "refund once")
	for i in 3:
		bench.contribute(bag)
	builder.use(bench)
	check(builder.panel.is_open and builder.panel.title.text.contains("Crafting"), "empty workbench")
	builder.close()
	await frames(3)
	var wall := site_at(Piece.WALL, BASE + Vector3(6, 0, 0))
	var door := site_at(Piece.DOOR, BASE + Vector3(9, 0, 0))
	await frames(2)
	var blocked := site_at(Piece.WALL, BASE + Vector3(15, 0, 0), false)
	packed.remove(0, 2)
	blocked.contribute(packed)
	blocked.contribute(packed)
	builder.player.teleport_to(blocked.global_position + Vector3.UP * 0.1)
	await frames(3)
	var before := packed.count_of(SCRAP)
	check(not blocked.contribute(packed).is_empty() and packed.count_of(SCRAP) == before, "occupied footprint prevents final payment")
	builder.player.teleport_to(BASE + Vector3(0, 0.1, 3))
	blocked.cancel(packed)
	var probe := ConstructionSite.new()
	probe.setup(Piece.WALL)
	builder.add_child(probe)
	check(not builder.placement.terrain(probe, wall.global_position, 0), "no overlap")
	var straight := SitePlacement.snap(probe, BASE + Vector3(3.2, 0, 0), 0)
	check(straight.distance_to(BASE + Vector3(3, 0, 0)) < 0.03 and builder.placement.terrain(probe, straight, 0), "straight snap")
	var corner := SitePlacement.snap(probe, BASE + Vector3(4.5, 0, 1.4), PI / 2)
	check(corner.distance_to(BASE + Vector3(4.6, 0, 1.6)) < 0.03 and builder.placement.terrain(probe, corner, PI / 2), "corner snap")
	var doorway := door.global_position + Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(doorway + Vector3.BACK, doorway + Vector3.FORWARD)
	var space := door.get_world_3d().direct_space_state
	check(not space.intersect_ray(ray).is_empty() and door.toggle(), "closed door")
	await frames(35)
	check(space.intersect_ray(ray).is_empty(), "open doorway clear")
	builder.player.teleport_to(door.global_position + Vector3.UP * 0.05)
	await frames(3)
	check(not door.toggle(), "door cannot crush player")
	builder.player.teleport_to(BASE + Vector3(0, 0.1, 3))
	await frames(3)
	check(door.toggle(), "close")
	await frames(35)
	check(not space.intersect_ray(ray).is_empty(), "closed door blocks")
	door.toggle()
	var pump := site_at(Piece.PUMP, BASE + Vector3(0, 0, -8))
	builder.pumps.append(pump)
	pump.produce(95)
	check(pump.stored == 3, "production")
	var full := PlayerInventory.new()
	full.try_add(SCRAP, 100)
	pump.collect(full)
	check(pump.stored == 3, "no oil loss")
	pump.collect(bag)
	pump.collect(bag)
	check(bag.count_of(ConstructionSite.OIL) == 3 and pump.stored == 0, "collect once")
	pump.produce(70)
	pump.produce(1200)
	check(pump.stored == ConstructionSite.CAPACITY and not pump.model.is_processing(), "tank capped")
	var oil_bag := PlayerInventory.new()
	pump.collect(oil_bag)
	check(pump.model.is_processing(), "pump restarts")
	pump.produce(70)
	var shop := site_at(Piece.SHOP, BASE + Vector3(-15, 0, 0), false)
	var stock := PlayerInventory.new()
	stock.try_add(SCRAP, 20)
	for i in 20:
		shop.contribute(stock)
	check(shop.paid == 20 and not shop.complete(), "first trip")
	stock.try_add(SCRAP, 5)
	for i in 5:
		shop.contribute(stock)
	check(shop.complete(), "second trip")
	await frames(3)
	check(not builder.placement.terrain(probe, shop.global_position, 0), "keep bay clear")
	var car := scene.get_node("Car") as RigidBody3D
	car.global_position = shop.global_position + Vector3(0, -1.85, 12)
	car.rotation = Vector3.ZERO
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	builder.interaction._enter(car.get_node("DriverSeat"))
	await frames(10)
	key(KEY_B)
	check(not builder.panel.is_open and not shop.contains_vehicle(car), "outside, driving")
	for i in 135:
		car.linear_velocity = Vector3(0, car.linear_velocity.y, -5)
		await physics_frame
	car.linear_velocity = Vector3.ZERO
	check(shop.contains_vehicle(car), "sedan drove into bay %s" % shop.to_local(car.global_position))
	builder.interaction._try_exit()
	await frames(5)
	builder.camera.set_process(false)
	builder.camera.global_position = shop.to_global(Vector3(2, 1.6, 5.3) * ConstructionSite.BAY_SCALE)
	builder.camera.look_at(shop.to_global(Vector3(3.9, 1.1, 5.3) * ConstructionSite.BAY_SCALE))
	var rig := VehiclePartsRig.of(car)
	if not rig.is_open():
		rig.access.toggle()
	await frames(8)
	builder.use(shop)
	check(builder.vehicle == car and builder.aimed() == shop, "workshop access")
	var parts := VehiclePartsState.of(car)
	builder.service(&"oil_filter")
	check(not parts.has_part(&"oil_filter"), "remove through parts service " + builder.panel.notice.text)
	builder.service(&"oil_filter")
	check(parts.has_part(&"oil_filter"), "install through parts service")
	car.global_position += Vector3.BACK * 13
	builder.service(&"oil_filter")
	check(parts.has_part(&"oil_filter"), "outside modification denied")
	builder.close()
	probe.free()
	var partial := site_at(Piece.WALL, BASE + Vector3(12, 0, 0), false)
	partial.contribute(bag)
	builder.persistence = true
	builder.dirty = true
	await frames(2)
	check(FileAccess.file_exists(builder.save_path), "automatic save")
	var path := builder.save_path
	var carried := bag.count_of(SCRAP)
	builder.free()
	await frames(2)
	builder = Construction.new()
	builder.persistence = false
	scene.add_child(builder)
	builder.save_path = path
	builder.restore()
	builder.restore()
	await frames(3)
	check(bag.count_of(SCRAP) == carried, "restore grants no extra supplies")
	var sites := get_nodes_in_group(&"construction_sites")
	check(sites.size() == 7, "restored site count")
	for site: ConstructionSite in sites:
		if site.kind == Piece.DOOR:
			check(site.opened and space.intersect_ray(ray).is_empty(), "restored open")
		elif site.kind == Piece.PUMP:
			check(site.stored == 2, "restored oil")
		elif site.global_position.x > BASE.x + 11:
			check(site.paid == 1, "restored delivery")
	DirAccess.remove_absolute(path)
	var steep := ConstructionSite.new()
	steep.setup(Piece.BENCH)
	builder.add_child(steep)
	pad.rotation.z = deg_to_rad(9)
	await frames(3)
	check(builder.placement.terrain(steep, BASE + Vector3(0, 0, 18), 0), "mild slope allowed")
	pad.rotation.z = deg_to_rad(26)
	await frames(3)
	check(not builder.placement.terrain(steep, BASE + Vector3(0, 0, 18), 0), "steep rejected")
	print("Construction: ", checks, " checks, ", faults, " failed")
	quit(int(faults > 0))
