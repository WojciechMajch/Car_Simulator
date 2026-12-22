class_name AttachmentService
extends Node

const Mount = VehicleAttachments.Mount
const REACH := 2.6
var builder: Construction
var rules: AttachmentRules
var combat := MountedCombat.new()
var rigs: Array[VehicleAttachments] = []
var nearby: VehicleAttachments
var slot := -1
var delivering := false
var progress := 0.0
var hp := Label.new()
var pending_save := false


func setup(controller: Construction, settings: AttachmentRules) -> void:
	builder = controller
	rules = settings
	builder.add_child(self)
	add_child(combat)
	builder.panel.attachments_requested.connect(menu)
	builder.panel.mount_requested.connect(order)
	builder.panel.return_requested.connect(builder.refresh_garage)
	builder.prompt.get_parent().add_child(hp)
	hp.position = Vector2(16, 44)
	hp.theme_type_variation = &"HudLabel"
	hp.hide()


func rig_for(car: RigidBody3D) -> VehicleAttachments:
	var rig := car.get_node_or_null(^"Attachments") as VehicleAttachments
	if not rig:
		rig = VehicleAttachments.new()
		rig.setup(car, rules)
	if not rigs.has(rig):
		rigs.append(rig)
		rig.changed.connect(_mark_dirty)
		rig.tree_exiting.connect(_remove.bind(rig), CONNECT_ONE_SHOT)
	return rig


func _mark_dirty() -> void:
	# Several flame contacts can affect plating in the same frame.
	pending_save = true


func _remove(rig: VehicleAttachments) -> void:
	rigs.erase(rig)
	_mark_dirty()


func _available() -> bool:
	return is_instance_valid(builder.station) and builder.aimed() == builder.station \
		and is_instance_valid(builder.vehicle) and builder.bay_vehicle() == builder.vehicle \
		and VehicleOwnership.can_drive(builder.vehicle, builder.interaction.get_peer_id())


func menu() -> void:
	if not _available():
		builder.panel.notice.text = "Park a vehicle you can drive inside the workshop."
		return
	builder.panel.attachments(rig_for(builder.vehicle))


func order(id: int) -> void:
	if not _available():
		return
	var rig := rig_for(builder.vehicle)
	if not rig.plan(id, builder.station):
		builder.panel.notice.text = "Stop the vehicle or check existing plans."
		return
	builder.close()
	builder.interaction.show_message("Walk up to the amber mount and hold E")


func _unhandled_input(event: InputEvent) -> void:
	if not (event.is_action_pressed("inventory_next") or event.is_action_pressed("inventory_previous")):
		return
	var car := builder.interaction.get_occupied_vehicle()
	if not car or builder.equipment.is_menu_open() or builder.player.controls_locked:
		return
	var rig := car.get_node_or_null(^"Attachments") as VehicleAttachments
	if rig and rig.fitted(Mount.BURNER) and rig.fitted(Mount.RACK):
		combat.selected = Mount.RACK if combat.selected == Mount.BURNER else Mount.BURNER
		get_viewport().set_input_as_handled()


func update_driver(delta: float) -> void:
	if pending_save and builder.last_save >= 0.5:
		pending_save = false
		builder.dirty = true
	var car := builder.interaction.get_occupied_vehicle()
	var rig: VehicleAttachments = car.get_node_or_null(^"Attachments") if car else null
	var enabled := car != null and not builder.equipment.is_menu_open() and not builder.player.controls_locked \
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and get_window().has_focus()
	combat.drive(rig, get_viewport().get_camera_3d(), enabled, delta)
	hp.visible = builder.player.active and builder.player.health < builder.player.max_health
	if hp.visible:
		hp.text = "HP  %d" % ceili(builder.player.health)
	if car or builder.equipment.is_menu_open():
		delivering = false
		nearby = null


func _nearest() -> void:
	var best := REACH
	nearby = null
	slot = -1
	var eyes := builder.camera.global_position
	for rig in rigs:
		if rig.car.is_destroyed() or not VehicleOwnership.can_drive(rig.car, builder.interaction.get_peer_id()):
			continue
		var ids := rig.plans.keys()
		if builder.equipment.equipped_item is EquippedJerryCan and rig.fitted(Mount.BURNER):
			ids.append(Mount.BURNER)
		for id: int in ids:
			var point := rig.models[id].global_position
			var distance := eyes.distance_to(point)
			if distance >= best:
				continue
			var ray := PhysicsRayQueryParameters3D.create(eyes, point, 1, [builder.player.get_rid()])
			var hit := builder.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and (hit.collider != rig.car or hit.position.distance_to(point) > 0.35):
				continue
			nearby = rig
			slot = id
			best = distance


func start_delivery() -> bool:
	_nearest()
	delivering = nearby != null
	progress = 0
	return delivering


func update_on_foot(delta: float) -> bool:
	var previous := nearby
	var previous_slot := slot
	_nearest()
	if previous != nearby or previous_slot != slot or not Input.is_action_pressed("trunk_interact"):
		delivering = false
		progress = 0
	if not nearby:
		return false
	builder.interaction.prompt_label.hide()
	builder.equipment.set_on_target(true)
	builder.prompt.show()
	builder.prompt.set_hold("E", _filled() if delivering else 0.0)
	if nearby.fitted(slot):
		builder.prompt.text = "Flamethrower   %.1f / %.1f L   ·   Hold E to fill from Jerry Can" % [nearby.fuel, rules.capacity_liters]
		if delivering:
			var can := builder.equipment.equipped_item as EquippedJerryCan
			var moved := can.draw_liters(minf(4.0 * delta, rules.capacity_liters - nearby.fuel))
			nearby.fuel += moved
			if moved <= 0:
				delivering = false
				builder.interaction.show_message("Reservoir full" if nearby.fuel >= rules.capacity_liters else "Jerry Can empty")
			else:
				_mark_dirty()
		return true
	builder.prompt.text = "%s   ·   %d / %d Metal Scrap\nHold E to build   ·   Carrying %d" % [
		VehicleAttachments.LABELS[slot], nearby.plans[slot], nearby.cost(slot), builder.bag.count_of(ConstructionSite.SCRAP)]
	if delivering:
		progress += delta
		if progress >= Construction.DELIVERY_TIME:
			progress -= Construction.DELIVERY_TIME
			if not nearby.contribute(slot, builder.bag):
				delivering = false
				builder.interaction.show_message("Bring Metal Scrap and keep the vehicle parked")
	return true


## How far the nearby mount is filled or built, 0..1.
func _filled() -> float:
	if nearby.fitted(slot):
		return nearby.fuel / rules.capacity_liters
	return (nearby.plans[slot] + progress / Construction.DELIVERY_TIME) / nearby.cost(slot)


func snapshot() -> Dictionary:
	var result := {}
	for rig in rigs:
		# Only authored vehicles have durable identities in this project. A newly
		# restocked dealership car must never inherit another instance's kit.
		if rig.car.owner == builder.get_parent() and not rig.car.is_queued_for_deletion():
			result[String(rig.car.name)] = rig.snapshot()
	return result


func restore(records: Dictionary) -> void:
	for child in builder.get_parent().get_children():
		if child is RigidBody3D and child.owner == builder.get_parent() and records.has(String(child.name)):
			rig_for(child).restore(records[String(child.name)])
