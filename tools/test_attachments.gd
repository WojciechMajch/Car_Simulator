extends SceneTree
## godot --headless -s tools/test_attachments.gd
const M = VehicleAttachments.Mount
const BASE := Vector3(150, 450, 200)
const SCRAP = ConstructionSite.SCRAP
var checks := 0
var failed := 0
var builder: Construction
var rig: VehicleAttachments
var bay: ConstructionSite
var bag: PlayerInventory


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ", label)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func pay(id: int) -> void:
	var before := bag.count_of(SCRAP)
	var required: int = rig.cost(id) - rig.plans.get(id, 0)
	for i in required:
		check(rig.contribute(id, bag), "pay " + str(id))
	check(before - bag.count_of(SCRAP) == required, "exact cost")


func park(body: RigidBody3D, at: Vector3) -> void:
	body.global_position = at + Vector3.UP * (-1.9 if body.name == "Car" else 0.18)
	body.rotation = Vector3.ZERO
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.sleeping = false


func run() -> void:
	var scene := (load("res://island.tscn") as PackedScene).instantiate()
	builder = scene.get_node("Construction")
	builder.persistence = false
	root.add_child(scene)
	current_scene = scene
	bag = builder.bag
	bag.try_add(SCRAP, 60)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120, 1, 120)
	shape.shape = box
	floor_body.add_child(shape)
	scene.add_child(floor_body)
	floor_body.position = BASE - Vector3.UP * 0.5
	bay = ConstructionSite.new()
	bay.setup(ConstructionSite.Piece.SHOP)
	builder.add_child(bay)
	bay.position = BASE
	bay.paid = 25
	bay.reserve()
	var car := scene.get_node("Car") as RigidBody3D
	var other := scene.get_node("Billiard") as RigidBody3D
	var service := builder.outfitting
	var combat := service.combat
	park(car, BASE)
	park(other, BASE + Vector3(20, 0, 0))
	builder.player.teleport_to(BASE + Vector3(2, 0.1, 4))
	builder.camera.set_process(false)
	builder.camera.global_position = BASE + Vector3(2, 1.6, 4)
	builder.camera.look_at(BASE + Vector3(3.51, 1.1, 4.64))
	await frames(95)
	builder.use(bay)
	builder.panel.attachments_requested.emit()
	check(builder.panel.rows.get_child_count() == 5, "four mount options plus return")
	builder.panel.mount_requested.emit(M.FRONT)
	rig = service.rig_for(car)
	check(rig.plans.size() == 6 and not builder.panel.is_open, "six uncharged plates")
	if rig.plans.size() != 6:
		print(car.position, car.linear_velocity, builder.aimed(), builder.panel.notice.text)
		quit(1)
		return
	var initial := bag.count_of(SCRAP)
	builder.player.teleport_to(BASE + Vector3(-2, 0.05, -1))
	builder.camera.global_position = BASE + Vector3(-2, 1.6, -1)
	await frames(2)
	check(service.slot == M.LEFT_FRONT, "closest plate")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	Input.parse_input_event(key)
	await frames(47)
	key.pressed = false
	Input.parse_input_event(key)
	await frames(2)
	check(rig.fitted(M.LEFT_FRONT) and bag.count_of(SCRAP) == initial - 2, "hold to build")
	pay(M.FRONT)
	var damage := car.get_node("VehicleDamage") as VehicleDamage
	var hp := damage.health
	car.apply_bullet_damage(12, rig.models[M.FRONT].global_position, Vector3.FORWARD)
	check(damage.health == hp and rig.armor[M.FRONT] == 33, "armor protects hull")
	car.apply_bullet_damage(36, rig.models[M.FRONT].global_position, Vector3.FORWARD)
	check(damage.health == hp - 3 and not rig.fitted(M.FRONT), "plate destroyed and excess transmitted")
	check(get_nodes_in_group(VehicleDestructionFX.DEBRIS_GROUP).size() > 0, "detached plate")
	check(rig.plan(M.FRONT, bay) and not rig.plans.has(M.LEFT_FRONT), "replace missing only")
	pay(M.FRONT)
	rig.contribute(M.REAR, bag)
	rig.plan(M.BURNER, bay)
	rig.contribute(M.BURNER, bag)
	rig.contribute(M.BURNER, bag)
	var count := bag.count_of(SCRAP)
	car.linear_velocity = Vector3.BACK * 2
	await frames(4)
	check(rig.plans.is_empty() and rig.armor.size() == 2, "movement cancels only plans")
	var refunds := get_nodes_in_group(&"attachment_refunds")
	check(refunds.size() == 3 and bag.count_of(SCRAP) == count, "three physical drops")
	for drop in refunds:
		check(absf(drop.global_position.y - BASE.y) < 0.2 and drop.collect(bag) and not drop.collect(bag), "collect once")
	check(bag.count_of(SCRAP) == count + 3, "paid pieces recovered")
	park(car, BASE)
	await frames(75)
	check(rig.plan(M.RAM, bay), "ram plan")
	pay(M.RAM)
	check(rig.plan(M.RACK, bay), "rack plan")
	pay(M.RACK)
	check(rig.spears.size() == 5, "initial load")
	for i in 5:
		check(combat.launch(rig, BASE + Vector3(0, 1, 21)), "spear launched")
		await frames(28)
	check(not combat.launch(rig, BASE) and rig.spears.is_empty(), "empty rack")
	park(car, BASE)
	await frames(75)
	check(rig.plan(M.RACK, bay), "single reload")
	pay(M.RELOAD)
	check(rig.spears.size() == 1, "one spear restored")
	check(rig.plan(M.BURNER, bay), "burner plan")
	pay(M.BURNER)
	check(not combat.flame(rig, Vector3.FORWARD, 1), "dry firing blocked")
	bag.select(1)
	bag.state_at(1).fuel_liters = 6.0
	builder.camera.global_position = BASE + Vector3(-1.85, 1.6, -0.25)
	await frames(2)
	key.pressed = true
	Input.parse_input_event(key)
	await frames(32)
	key.pressed = false
	Input.parse_input_event(key)
	await frames(2)
	check(rig.fuel > 1.5 and is_equal_approx(rig.fuel + bag.state_at(1).fuel_liters, 6), "jerry transfer")
	rig.plan(M.RACK, bay)
	rig.contribute(M.RELOAD, bag)
	builder.save_path = "user://attachment_test_%d.bin" % OS.get_process_id()
	builder.save()
	var file := FileAccess.open(builder.save_path, FileAccess.READ)
	file.get_var(false)
	var saved: Dictionary = file.get_var(false)
	file.close()
	DirAccess.remove_absolute(builder.save_path)
	check(saved.has("Car"), "persistent identity")
	park(car, BASE + Vector3(20, 0, 12))
	await frames(65)
	check(rig.plans.is_empty() and rig.spears.size() == 1 and get_nodes_in_group(&"attachment_refunds").size() == 1, "leaving cancels refill")
	var victim := other.get_node("VehicleDamage") as VehicleDamage
	var old := victim.health
	if not rig.fitted(M.BURNER):
		quit(1)
		return
	var origin := rig.models[M.BURNER].global_position
	var amount := rig.fuel
	var aim := other.to_global(other.center_of_mass)
	var original_range := rig.rules.flame_range
	rig.rules.flame_range = 2
	combat.flame(rig, origin.direction_to(aim), 0.05)
	check(not combat.burning.has(other), "flame range limit")
	rig.rules.flame_range = original_range
	rig.fuel = amount
	Input.action_press("weapon_fire")
	combat.drive(rig, builder.camera, false, 0.1)
	Input.action_release("weapon_fire")
	check(rig.fuel == amount and not combat.status.visible, "disabled controls cannot fire")
	combat.drive(rig, builder.camera, true, 0.1)
	check(combat.status.visible and combat.status.text.contains("Spears  1"), "weapon HUD")
	builder.interaction._enter(car.get_node("DriverSeat"))
	await frames(2)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	root.push_input(wheel)
	check(combat.selected == M.RACK, "switch weapon")
	builder.interaction._try_exit()
	await frames(2)
	check(rig.spears.size() == 1 and rig.fuel == amount, "enter and exit keeps ammunition")
	origin = rig.models[M.BURNER].global_position
	check(combat.flame(rig, origin.direction_to(aim), 0.5), "fire")
	check(is_equal_approx(rig.fuel, amount - 0.4) and combat.burning.has(other), "fuel and ignition")
	await frames(30)
	check(victim.health < old, "burn damage")
	check(combat.flame(rig, Vector3.RIGHT, 8.0) and rig.fuel == 0 and not combat.flame(rig, Vector3.RIGHT, 0.1), "exhaustion")
	combat.ignite(other, rig.rules, aim)
	await frames(205)
	check(combat.burning.is_empty(), "burn expires")
	old = victim.health
	check(combat.launch(rig, aim), "direct hit")
	await frames(23)
	check(victim.health < old and other.linear_velocity.length() > 0.1, "explosion damage and impulse")
	combat.ignite(builder.player, rig.rules, builder.player.global_position)
	await frames(6)
	check(builder.player.health < builder.player.max_health, "player burn")
	var spare := scene.get_node("Rancher") as RigidBody3D
	var copy := service.rig_for(spare)
	copy.restore(saved.Car)
	check(copy.armor == rig.armor and copy.spears.size() == 1 and copy.fuel == amount and copy.fitted(M.RAM), "mount state round trip")
	park(car, BASE + Vector3(-20, 0, 12))
	park(spare, BASE + Vector3(-20, 0, 0))
	await frames(70)
	for i in 36:
		car.linear_velocity = Vector3(0, car.linear_velocity.y, -24)
		await physics_frame
		if rig.ram_cooldown > 0:
			break
	check(rig.ram_cooldown > 0 and spare.linear_velocity.length() > 2, "frontal ram contact")
	check(copy.ram_cooldown == 0, "rear contact does not boost")
	for speed in [4.0, 20.0]:
		park(car, BASE + Vector3(-20, 0, 10))
		park(spare, BASE + Vector3(-20, 0, 0))
		await frames(60)
		if speed > 10:
			car.rotation.y = PI / 2
		for i in 115:
			car.linear_velocity = Vector3(0, car.linear_velocity.y, -speed)
			await physics_frame
			if spare.linear_velocity.length() > 0.8:
				break
		check(spare.linear_velocity.length() > 0.8 and rig.ram_cooldown == 0, "no bonus at low speed or side impact")
	await frames(90)
	for body in scene.get_children():
		if not body is RigidBody3D or body.owner != scene or not VehiclePartsState.of(body):
			continue
		var mounts := service.rig_for(body)
		var bounds := mounts.bounds
		var original: Transform3D = body.global_transform
		body.global_transform = Transform3D(Basis.IDENTITY, BASE + Vector3.UP * 1.1 - bounds.get_center())
		check(bay.contains_vehicle(body), "workshop fits " + body.name)
		body.global_transform = original
	print("Attachments: ", checks, " checks, ", failed, " failed")
	quit(int(failed > 0))
