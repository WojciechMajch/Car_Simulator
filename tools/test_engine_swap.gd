extends SceneTree
## Run with godot --headless --path . --fixed-fps 60 -s tools/test_engine_swap.gd
##
## Whole engines: every engine type a car takes fits inside its engine bay
## (no part through hood, fenders, grille or firewall, not floating, not tiny)
## and the closed hood clears it; pulling the engine (hood open, engine off,
## car standing) leaves a car that will not start; fitting one takes over its
## specs, sound, model and part conditions; engines that do not fit are
## refused; engines are heavy items; the junkyard sells used engines priced
## by condition (never a profit on buy-and-sell) and drops them in the red
## zone when the inventory is full; rich loot sometimes holds an engine.
## Single player only.

const Fit := preload("res://tools/fit_engine_bays.gd")
const CARS: Array[String] = ["billiard", "volkswerk_passant", "crawford_homestead", "kingsley_eldoro",
	"chevelle_impaler", "chevelle_outrider", "duke_contender", "rancher", "kingsley_boulevard"]
const ENGINES := {
	&"i3": "res://resources/items/engines/engine_i3.tres", &"i4": "res://resources/items/engines/engine_i4.tres",
	&"i6": "res://resources/items/engines/engine_i6.tres", &"v6": "res://resources/items/engines/engine_v6.tres",
	&"v8": "res://resources/items/engines/engine_v8.tres",
}
const EPSILON: float = 0.005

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
	await _check_bays()
	await _check_swap_and_trade()
	print("engine swap test: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


# --- Every engine fits every bay it is allowed in ----------------------------

func _check_bays() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	for car: String in CARS:
		var vehicle := (load("res://vehicles/%s.tscn" % car) as PackedScene).instantiate() as RigidBody3D
		vehicle.freeze = true
		stage.add_child(vehicle)
		await frames(1)
		var model := vehicle.get_node(^"car_model") as Node3D
		var mount := VehiclePartsService.mount_of(vehicle)
		var bay := model.get_node_or_null(^"EngineBay") as VehicleEngineBay
		check(mount != null and mount.fit != null and bay != null, "%s has an engine mount, a fit and an engine bay" % car)
		if mount == null or mount.fit == null or bay == null:
			continue
		check(mount.fit.allows(mount.engine_item.engine_type), "%s ships with an engine that fits it" % car)
		var box: AABB = bay.bounds()
		var hood := (vehicle.get_node(^"Hood") as VehicleHood).hood_mesh as MeshInstance3D
		var firewall: float = Fit.firewall_x(Fit._relative(hood, model) * hood.get_aabb())
		var axis: float = _front_axle_centre(vehicle, model)
		var grille: float = INF
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			if String(node.name).to_lower().begins_with("gril"):
				grille = minf(grille, Fit._bounds_in(node as Node3D, model).position.x)
		for type: StringName in mount.fit.mounts:
			mount.install_engine(load(ENGINES[type]) as EngineDefinition)
			var engine: AABB = _engine_box(mount, model)
			var inside: bool = box.grow(EPSILON).encloses(engine)
			check(inside, "%s: %s inside the engine bay (%s in %s)" % [car, type, engine, box])
			check(engine.position.y - box.position.y < 0.05, "%s: %s sits on the bay floor (not floating)" % [car, type])
			var gap: float = engine.position.x - firewall
			check(gap >= 0.0 and gap <= 0.02, "%s: %s back against the firewall (gap %.3f m)" % [car, type, gap])
			check(engine.end.x < grille, "%s: %s clear of the grille" % [car, type])
			if String(type).begins_with("v"):
				var crank: float = _block_centre_z(mount, model)
				check(absf(crank - axis) <= 0.01, "%s: %s crankshaft on the centre line (off %.3f m)" % [car, type, crank - axis])
			check(engine.size.x > box.size.x * 0.3 and engine.size.z > box.size.z * 0.3,
				"%s: %s is not tiny in its bay" % [car, type])
			# The closed hood: every ray down over the engine hits the hood above it.
			var underside: float = Fit.hood_underside(hood, Fit._relative(hood, model),
				Rect2(engine.position.x, engine.position.z, engine.size.x, engine.size.z))
			check(underside > engine.end.y, "%s: closed hood clears the %s (%.3f over %.3f)" % [car, type, underside, engine.end.y])
		vehicle.queue_free()
	# The Sedan has no hood and no engine mount: it keeps its service point.
	var sedan := (load("res://vehicles/sedan.tscn") as PackedScene).instantiate()
	check(sedan.find_child("EngineMount", true, false) == null, "sedan has no engine mount (no swap)")
	sedan.free()
	stage.queue_free()
	await frames(2)


## The car's centre line: midway between the front wheels.
func _front_axle_centre(vehicle: Node, model: Node3D) -> float:
	var wheels: Array[AABB] = []
	for wheel: Node3D in vehicle.get("wheels"):
		wheels.append(Fit._bounds_in(wheel, model))
	wheels.sort_custom(func(a: AABB, b: AABB) -> bool: return a.get_center().x > b.get_center().x)
	return (wheels[0].get_center().z + wheels[1].get_center().z) * 0.5


## Centre of the engine block across the car: where the crankshaft runs.
func _block_centre_z(mount: VehicleEngineMount, model: Node3D) -> float:
	var block := mount.get_model().find_child("Engine_Block", true, false) as MeshInstance3D
	return (model.global_transform.affine_inverse() * block.global_transform * block.get_aabb()).get_center().z


func _engine_box(mount: VehicleEngineMount, model: Node3D) -> AABB:
	var box := AABB()
	var to_model: Transform3D = model.global_transform.affine_inverse()
	for node: Node in mount.get_model().find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var part: AABB = to_model * mesh.global_transform * mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	return box


# --- Pull, fit, trade ---------------------------------------------------------

func _check_swap_and_trade() -> void:
	var scene := (load("res://island.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(30)
	var service := VehiclePartsService.find(self)
	var interaction := scene.get_node(^"VehicleInteraction") as VehicleInteraction
	var player := scene.get_node(^"Player") as PlayerController
	var kit := scene.get_node(^"PlayerCamera/Equipment") as PlayerEquipment
	var inventory: PlayerInventory = kit.inventory
	var wallet: PlayerWallet = kit.wallet
	var me: int = interaction.get_peer_id()
	for slot in inventory.slot_count:
		inventory.put(slot, null)

	var car := scene.get_node(^"VolkswerkPassant") as RigidBody3D
	VehicleOwnership.set_owner_id(car, me)
	car.freeze = true
	var state := VehiclePartsState.of(car)
	var rig := VehiclePartsRig.of(car)
	var mount := VehiclePartsService.mount_of(car)
	var drivetrain := car.get("drivetrain") as Drivetrain
	var original_specs := car.get("engine_specs") as EngineSpecs
	for slot: VehiclePartSlot in state.get_slots():
		state.set_condition(slot.id, 100.0)
	state.set_condition(&"spark_plugs_2", 42.0)
	state.take_part(&"oil_filter")

	# Rules: hood open, engine off, standing still.
	check(rig.engine_target != null and rig.engine_target.collision_layer == 0, "engine target not aimable with the hood closed")
	check(service.remove_engine(me, inventory, car) == VehiclePartsService.ERR_CLOSED, "closed hood: no engine pull")
	rig.access.toggle()
	await frames(2)
	check(rig.engine_target.collision_layer == ItemPickup.QUERY_LAYER, "engine target aimable with the hood open")
	check(rig.engine_target.get_hold_seconds(interaction) >= 8.0, "pulling an engine is a long hold")
	drivetrain.engine.set_running(true)
	check(service.remove_engine(me, inventory, car) == VehiclePartsService.ERR_ENGINE_RUNNING, "running engine: no pull")
	drivetrain.engine.set_running(false)
	car.freeze = false
	car.linear_velocity = Vector3(4, 0, 0)
	check(service.remove_engine(me, inventory, car) == VehiclePartsService.ERR_MOVING, "moving car: no pull")
	car.linear_velocity = Vector3.ZERO
	car.freeze = true
	await frames(1)

	# Pull it: the engine and its parts go into the inventory.
	var slots_before: int = state.get_slots().size()
	check(service.remove_engine(me, inventory, car) == "", "engine pulled")
	await frames(1)
	var pulled := inventory.item_at(0) as EngineDefinition
	var pulled_state: Dictionary = inventory.state_at(0)
	var parts: Dictionary = pulled_state.get(EngineDefinition.STATE_PARTS, {})
	check(pulled != null and pulled.engine_type == &"i4", "the inline 4 is in the inventory")
	check(parts.size() == slots_before - 1 and is_equal_approx(float(parts.get(&"spark_plugs_2", 0.0)), 42.0)
		and not parts.has(&"oil_filter"), "the engine keeps its part conditions and missing parts")
	check(String(pulled_state.get(EngineDefinition.STATE_SPECS, "")) == original_specs.resource_path, "the engine keeps the car's specs")
	check(not state.has_engine and not mount.has_engine() and mount.get_model() == null, "no engine model left in the car")
	check(state.get_slots().is_empty() and rig.targets.is_empty(), "the part slots left with the engine")
	check(not state.can_start() and state.start_problem() == "No engine", "the car does not start: No engine")
	check(state.summary() == "No engine", "the car reads No engine")
	check(is_equal_approx(player.carry_speed_factor, pulled.carry_speed_factor) and pulled.carry_speed_factor < 1.0,
		"carrying an engine slows the player")
	check(inventory.space_for(pulled) == inventory.slot_count - 1, "an engine takes a whole slot and does not stack")
	var trunk := car.find_child("Trunk", true, false) as VehicleTrunk
	check(trunk != null and trunk.inventory != null and trunk.inventory.space_for(pulled) >= 1, "an engine fits in a trunk")

	# Wrong engine: refused with a clear message.
	inventory.selected = 1
	var v8 := load(ENGINES[&"v8"]) as EngineDefinition
	inventory.try_add(v8, 1, v8.create_state())
	inventory.selected = _slot_of(inventory, v8)
	var refused: String = service.install_engine(me, inventory, car, inventory.selected)
	check(refused.contains("does not fit"), "a V8 does not fit the Passant: %s" % refused)
	check(rig.engine_target.get_hold_problem(interaction).contains("does not fit"), "the hold is refused before it starts")
	check(_slot_of(inventory, v8) >= 0 and not state.has_engine, "nothing changed after the refusal")

	# Fit an inline 6 with its own parts: the car takes over all of it.
	var i6 := load(ENGINES[&"i6"]) as EngineDefinition
	var i6_state: Dictionary = i6.create_state()
	i6_state[EngineDefinition.STATE_PARTS][&"spark_plugs_5"] = 17.0
	(i6_state[EngineDefinition.STATE_PARTS] as Dictionary).erase(&"battery")
	inventory.put(_slot_of(inventory, v8), null)
	inventory.try_add(i6, 1, i6_state)
	inventory.selected = _slot_of(inventory, i6)
	var old_audio := car.get("engine_audio") as Node
	check(service.install_engine(me, inventory, car, inventory.selected) == "", "inline 6 installed")
	await frames(2)
	check(state.has_engine and mount.has_engine() and mount.engine_item == i6, "engine model in the car")
	check(car.get("engine_specs") == i6.engine_specs and drivetrain.peak_engine_torque == i6.engine_specs.peak_engine_torque,
		"the car drives with the inline 6 specs")
	check((car.get("engine_audio") as Node).scene_file_path == i6.engine_audio.resource_path and is_instance_valid(car.get("engine_audio")),
		"the car sounds like the inline 6")
	check(state.cylinders == 6 and state.get_slots().size() == slots_before + 2, "six spark plug slots")
	check(is_equal_approx(state.get_condition(&"spark_plugs_5"), 17.0) and not state.has_part(&"battery"),
		"the car took the engine's part conditions")
	check(rig.targets.size() == state.get_slots().size(), "the rig shows the new engine's slots")
	check(state.start_problem() != "No engine", "the car has an engine again")
	check(old_audio == null or not is_instance_valid(old_audio) or old_audio.is_queued_for_deletion() or old_audio == car.get("engine_audio"),
		"old engine sound removed")

	# The old engine goes back in with the car's original specs.
	check(service.remove_engine(me, inventory, car) == "", "inline 6 pulled again")
	inventory.selected = _slot_of(inventory, pulled)
	check(service.install_engine(me, inventory, car, inventory.selected) == "", "inline 4 back in")
	check(car.get("engine_specs") == original_specs, "the original engine brings back the original specs")
	check(is_equal_approx(state.get_condition(&"spark_plugs_2"), 42.0) and not state.has_part(&"oil_filter"),
		"the original parts are back")
	inventory.put(_slot_of(inventory, i6), null)
	check(is_equal_approx(player.carry_speed_factor, 1.0), "walking speed back once no engine is carried")
	rig.access.toggle()

	# --- Junkyard ---------------------------------------------------------------
	var island := scene.get_node(^"IslandWorld") as IslandWorld
	var yard: Junkyard = island.junkyards[0]
	check(yard.engine_stock.size() == 5, "five used engines on offer")
	var full_prices: Dictionary = {}
	for type: StringName in ENGINES:
		var item := load(ENGINES[type]) as EngineDefinition
		full_prices[type] = roundi(yard.item_buy_price(item) * item.price_factor(item.create_state()))
	for type: StringName in full_prices:
		check(type == &"v8" or int(full_prices[type]) < int(full_prices[&"v8"]), "V8 is the most expensive (%s)" % type)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var worn: Dictionary = i6.used_state(rng, 10.0, 30.0)
	var good: Dictionary = i6.used_state(rng, 80.0, 95.0, 0.0)
	check(i6.price_factor(worn) < i6.price_factor(good) and i6.price_factor(good) <= 1.0, "price follows the condition")
	for slot in inventory.slot_count:
		inventory.put(slot, null)
	for index in yard.engine_stock.size():
		wallet.balance = 100000
		var item: EngineDefinition = yard.engine_stock[index]["item"]
		var price: int = yard.engine_price(index)
		check(price > 0 and yard.engine_price(index) == price, "%s has a price" % item.item_name)
		check(yard.buy_engine(wallet, inventory, index) == "", "bought a used %s" % item.item_name)
		check(wallet.balance == 100000 - price, "%s cost %d" % [item.item_name, price])
		var slot: int = _slot_of(inventory, item)
		check(slot >= 0 and (inventory.state_at(slot).get(EngineDefinition.STATE_PARTS, {}) as Dictionary).size() > 0,
			"the used %s comes with its parts" % item.item_name)
		var pays: int = yard.slot_sell_price(inventory, slot)
		check(pays < price, "selling the %s back pays less (%d < %d)" % [item.item_name, pays, price])
		check(yard.sell_item(wallet, inventory, slot) == "" and wallet.balance == 100000 - price + pays, "sold the %s back" % item.item_name)
	# Worst case over every yard: best sell multiplier against the cheapest buy.
	for each: Junkyard in island.junkyards:
		for type: StringName in ENGINES:
			var item := load(ENGINES[type]) as EngineDefinition
			check(each.item_sell_price(item) < each.item_buy_price(item), "%s: no profit on a %s" % [each.display_name, type])
	wallet.balance = 0
	check(yard.buy_engine(wallet, inventory, 0) == Junkyard.ERR_FUNDS, "no money, no engine")
	# Full inventory: the engine is put down in the red zone.
	var filler := load("res://resources/items/parts/radiator.tres") as ItemDefinition
	for slot in inventory.slot_count:
		inventory.put(slot, filler)
	wallet.balance = 100000
	var before: int = yard.get_children().size()
	check(yard.buy_engine(wallet, inventory, 4) == "", "bought with a full inventory")
	var dropped: PartPickup = null
	for child: Node in yard.get_children():
		if child is PartPickup and (child as PartPickup).item is EngineDefinition:
			dropped = child
	check(yard.get_children().size() == before + 1 and dropped != null, "the engine lies on the ground")
	check(dropped != null and yard.is_in_transaction_zone(dropped.global_position), "in the red zone")
	check(dropped != null and not (dropped.state.get(EngineDefinition.STATE_PARTS, {}) as Dictionary).is_empty(),
		"the dropped engine keeps its parts")
	inventory.put(0, null)
	check(dropped != null and dropped.collect(inventory) and inventory.item_at(0) is EngineDefinition, "and can be picked up")

	# --- Loot -------------------------------------------------------------------
	var rich := load("res://resources/loot/rich_loot.tres") as LootTable
	var engines: int = 0
	var rolls: int = 4000
	for seed_value in rolls:
		var roll_rng := RandomNumberGenerator.new()
		roll_rng.seed = seed_value
		for find: Dictionary in rich.roll(roll_rng):
			if find["item"] is EngineDefinition:
				engines += 1
				check((find["state"] as Dictionary).has(EngineDefinition.STATE_PARTS), "looted engines carry parts")
	check(engines > 0 and engines < rolls * 0.05, "engines are rare loot at rich POIs (%d of %d)" % [engines, rolls])
	for path: String in ["res://resources/loot/poi_loot.tres", "res://resources/loot/wreck_loot.tres"]:
		var any: bool = false
		for entry: LootEntry in (load(path) as LootTable).entries:
			any = any or entry.item is EngineDefinition
		check(not any, "no engines in %s" % path.get_file())


func _slot_of(inventory: PlayerInventory, item: ItemDefinition) -> int:
	for slot in inventory.slot_count:
		if inventory.item_at(slot) == item:
			return slot
	return -1
