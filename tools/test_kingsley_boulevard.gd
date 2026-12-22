extends SceneTree
## Run with godot --headless --path . --fixed-fps 60 -s tools/test_kingsley_boulevard.gd
##
## The Kingsley Boulevard: rests on its wheels, drives, steers and brakes on a
## flat floor; carries its logo flush on the tail; opens and closes its hood;
## stands off the road on the island; its parts and engine come out and go back
## in; trunk and tank work; the junkyard displays, sells and buys it.
## The engine bay bounds are checked in test_engine_swap.gd.
## Single player only.

const CAR := "res://vehicles/kingsley_boulevard.tscn"
const V6 := "res://resources/items/engines/engine_v6.tres"

var failures: int = 0
var checks: int = 0


func _initialize() -> void:
	call_deferred("run")


func frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func check(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", what)


func run() -> void:
	await _check_driving()
	await _check_island()
	print("Kingsley Boulevard test: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


# --- On a flat floor ----------------------------------------------------------

func _check_driving() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var ground := StaticBody3D.new()
	var plane := CollisionShape3D.new()
	plane.shape = WorldBoundaryShape3D.new()
	ground.add_child(plane)
	stage.add_child(ground)
	var car := (load(CAR) as PackedScene).instantiate() as RigidBody3D
	car.position.y = 0.3
	stage.add_child(car)
	await frames(180)
	check(absf(car.global_position.y) < 0.05, "rests with its origin on the ground (y %.3f)" % car.global_position.y)
	check(car.linear_velocity.length() < 0.05 and car.global_basis.y.y > 0.999, "stands still and level")
	for wheel: Node3D in car.get("wheels"):
		var box: AABB = _box(wheel)
		check(absf(box.position.y) < 0.05, "%s touches the ground (%.3f)" % [wheel.name, box.position.y])

	# The logo is a part of the model: on the tail panel, centred, not inside it.
	var model := car.get_node(^"car_model") as Node3D
	var logo: AABB = _box(model.get_node(^"Cube_005") as Node3D)
	check(absf(logo.get_center().x) < 0.02, "logo on the centre line")
	check(logo.end.z > 4.1 and logo.position.z < 4.1, "logo flush on the tail panel (z %.3f to %.3f)" % [logo.position.z, logo.end.z])

	# Hood: opens upwards, comes back to exactly where it was.
	var hood := car.get_node(^"Hood") as VehicleHood
	var closed: Transform3D = _in_car(car, hood.hood_mesh)
	var closed_top: float = _box(hood.hood_mesh).end.y
	hood.toggle()
	await create_timer(0.7).timeout
	check(_box(hood.hood_mesh).end.y > closed_top + 1.0, "hood opens")
	hood.toggle()
	await create_timer(0.7).timeout
	var shut: Transform3D = _in_car(car, hood.hood_mesh)
	check(shut.origin.distance_to(closed.origin) < 0.001 and shut.basis.x.distance_to(closed.basis.x) < 0.001, "hood closes flush")

	var drivetrain := car.get("drivetrain") as Drivetrain
	car.call("set_controls_enabled", true)
	drivetrain.toggle_engine()
	check(drivetrain.is_engine_running(), "engine starts")
	Input.action_press(&"clutch")
	await frames(10)
	drivetrain.request_shift(1)
	await frames(30)
	check(drivetrain.is_forward_selected(), "first gear engaged")
	Input.action_press(&"accelerate")
	Input.action_release(&"clutch")
	await frames(240)
	var forward: float = -car.linear_velocity.dot(car.global_basis.z)
	check(forward > 6.0, "drives forward (%.1f m/s)" % forward)
	check(absf(car.global_position.x) < 0.5, "tracks straight (%.2f m off)" % car.global_position.x)
	Input.action_release(&"accelerate")
	var heading: float = car.global_rotation.y
	Input.action_press(&"steer_right")
	await frames(60)
	Input.action_release(&"steer_right")
	var turned: float = rad_to_deg(angle_difference(heading, car.global_rotation.y))
	check(turned < -5.0, "steers right (%.1f degrees)" % turned)
	check(car.global_basis.y.y > 0.97, "does not roll over in the turn")
	var before: float = car.linear_velocity.length()
	Input.action_press(&"reverse")
	await frames(150)
	check(before > 3.0 and car.linear_velocity.length() < 0.5,
		"brakes to a stop (%.1f to %.2f m/s)" % [before, car.linear_velocity.length()])
	Input.action_release(&"reverse")
	stage.queue_free()
	await frames(2)


func _in_car(car: Node3D, node: Node3D) -> Transform3D:
	return car.global_transform.affine_inverse() * node.global_transform


func _box(node: Node3D) -> AABB:
	var mesh := node as MeshInstance3D
	return mesh.global_transform * mesh.get_aabb()


# --- On the island ------------------------------------------------------------

func _check_island() -> void:
	var scene := (load("res://island.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(120)
	var island := scene.get_node(^"IslandWorld") as IslandWorld
	var car := scene.get_node(^"KingsleyBoulevard") as RigidBody3D
	var kit := scene.get_node(^"PlayerCamera/Equipment") as PlayerEquipment
	var inventory: PlayerInventory = kit.inventory
	var wallet: PlayerWallet = kit.wallet
	var me: int = (scene.get_node(^"VehicleInteraction") as VehicleInteraction).get_peer_id()

	check(island.parked_vehicles.has(car), "one of the parked cars")
	var at: Vector3 = car.global_position
	check(absf(at.y - island.heightfield.get_surface_height(at.x, at.z)) < 0.3, "parked car stands on the ground")
	check(car.global_basis.y.y > 0.98, "parked car stands level")
	var roads := IslandRoadIndex.new()
	roads.build(island.heightfield)
	for corner: Vector3 in [Vector3(-1.3, 0, -3.9), Vector3(1.3, 0, -3.9), Vector3(-1.3, 0, 4.3), Vector3(1.3, 0, 4.3)]:
		var spot: Vector3 = car.to_global(corner)
		var gap: float = roads.clearance(spot.x, spot.z)
		check(gap > 3.0, "parked off the road (%.1f m clear)" % gap)
	for other: Node3D in island.parked_vehicles:
		check(other == car or other.global_position.distance_to(at) > 4.0, "clear of %s" % other.name)

	# Parts and the whole engine.
	for slot in inventory.slot_count:
		inventory.put(slot, null)
	VehicleOwnership.set_owner_id(car, me)
	var service := VehiclePartsService.find(self)
	var state := VehiclePartsState.of(car)
	for slot: VehiclePartSlot in state.get_slots():
		state.set_condition(slot.id, 100.0)
	check(service.remove_part(me, inventory, car, &"battery") == VehiclePartsService.ERR_CLOSED, "closed hood: no work on parts")
	(car.get_node(^"Hood") as VehicleHood).toggle()
	await frames(3)
	for slot: VehiclePartSlot in state.get_slots():
		check(service.remove_part(me, inventory, car, slot.id) == "" and not state.has_part(slot.id), "%s comes out" % slot.id)
		check(service.install_part(me, inventory, car, slot.id, _slot_of(inventory, slot.item)) == ""
			and state.has_part(slot.id), "%s goes back in" % slot.id)
	var mount := VehiclePartsService.mount_of(car)
	var v8: EngineDefinition = mount.engine_item
	check(v8.engine_type == &"v8" and mount.fit.allows(&"v6") and mount.fit.allows(&"i6")
		and not mount.fit.allows(&"i3") and not mount.fit.allows(&"i4"), "ships with a V8, takes V8, V6 and I6 only")
	check(service.remove_engine(me, inventory, car) == "" and not state.can_start(), "engine comes out, car does not start")
	var v6 := load(V6) as EngineDefinition
	inventory.try_add(v6, 1, v6.create_state())
	check(service.install_engine(me, inventory, car, _slot_of(inventory, v6)) == "" and mount.engine_item == v6, "V6 fits")
	check(service.remove_engine(me, inventory, car) == "", "V6 comes out")
	check(service.install_engine(me, inventory, car, _slot_of(inventory, v8)) == "" and state.can_start(), "V8 back in, car starts")
	inventory.put(_slot_of(inventory, v6), null)

	var trunk := car.get_node(^"Trunk") as VehicleTrunk
	check(trunk.inventory.slot_count == 10 and trunk.get_vehicle_name() == "Kingsley Boulevard", "trunk with 10 slots")
	var tank := car.get_node(^"FuelTank") as VehicleFuel
	tank.fuel_liters = 10.0
	check(is_equal_approx(tank.accept_fuel(20.0), 20.0) and is_equal_approx(tank.fuel_liters, 30.0), "takes fuel")

	# Junkyard: a yard that only deals in this car puts it on display.
	var yard: Junkyard = island.junkyards[0]
	var offer: JunkyardVehicleOffer = yard.catalog.offer_for(car)
	check(offer != null and offer.buy_price > offer.sell_price and offer.spawn_weight > 0.0, "in the junkyard catalog")
	var full_catalog: JunkyardCatalog = yard.catalog
	yard.catalog = full_catalog.duplicate() as JunkyardCatalog
	yard.catalog.vehicles = [offer] as Array[JunkyardVehicleOffer]
	yard.get_bay_vehicle(0).free()
	var stock := yard.spawn_display_vehicle(0) as RigidBody3D
	yard.catalog = full_catalog
	await frames(120)
	var floor_y: float = (yard.global_transform * Vector3(0, yard.floor_height, 0)).y
	check(stock.scene_file_path == CAR and VehicleOwnership.is_for_sale(stock), "on display for sale")
	check(absf(stock.global_position.y - floor_y) < 0.1, "stands on the yard floor (%.3f)" % (stock.global_position.y - floor_y))
	wallet.balance = 10000
	var price: int = yard.vehicle_price(stock)
	check(yard.buy_vehicle(wallet, me, stock) == "" and wallet.balance == 10000 - price
		and VehicleOwnership.is_owned_by(stock, me), "bought for %d" % price)
	await frames(90)
	var pays: int = yard.vehicle_sell_price(stock)
	check(pays < price, "no profit on buy and sell (%d < %d)" % [pays, price])
	check(yard.sell_vehicle(wallet, me, stock) == "" and wallet.balance == 10000 - price + pays
		and VehicleOwnership.is_for_sale(stock), "sold back for %d" % pays)


func _slot_of(inventory: PlayerInventory, item: ItemDefinition) -> int:
	for slot in inventory.slot_count:
		if inventory.item_at(slot) == item:
			return slot
	return -1
