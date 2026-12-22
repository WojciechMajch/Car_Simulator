class_name Construction
extends Node3D
## Persistent scene sibling of the terrain. Only this controller commits player actions.
const Piece = ConstructionSite.Piece
const DELIVERY_TIME := 0.35
const REACH := 3.8

@export var persistence := true
@export var attachment_rules := AttachmentRules.new()
var outfitting := AttachmentService.new()
@onready var player: PlayerController = $"../Player"
@onready var camera: PlayerCamera = $"../PlayerCamera"
@onready var equipment: PlayerEquipment = $"../PlayerCamera/Equipment"
@onready var interaction: VehicleInteraction = $"../VehicleInteraction"
@onready var bag := equipment.inventory

var placement := SitePlacement.new()
var panel := ConstructionPanel.new()
var prompt := Label.new()
var preview: ConstructionSite
var target: ConstructionSite
var station: ConstructionSite
var vehicle: Node3D
var holding: ConstructionSite
var elapsed := 0.0
var yaw := 0.0
var snapping := true
var requested := false
var valid := false
var save_path: String
var pumps: Array[ConstructionSite] = []
var dirty := false
var last_save := 0.0
var retry_in := 0.0
var restored := false


func _ready() -> void:
	placement.index_scenery($"../IslandWorld")
	var hud := CanvasLayer.new()
	hud.layer = 15
	add_child(hud)
	hud.add_child(prompt)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.position.y += 52
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_color_override("font_color", Color("f2e6c8"))
	prompt.add_theme_constant_override("outline_size", 5)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(panel)
	panel.selected.connect(begin)
	panel.dismissed.connect(close)
	panel.service_requested.connect(service)
	outfitting.setup(self, attachment_rules)
	save_path = "user://construction_%d.bin" % $"../IslandWorld".terrain_seed
	# Temporary testing supplies belong to a fresh inventory, even if the
	# construction controller is later recreated to restore a save.
	if not bag.has_meta(&"starter_supplies_checked"):
		bag.set_meta(&"starter_supplies_checked", true)
		if not persistence or not FileAccess.file_exists(save_path):
			bag.try_add(ConstructionSite.SCRAP, 40)
	if persistence:
		restore()


func _input(event: InputEvent) -> void:
	if not player.active or equipment.is_shop_open() or equipment.is_trunk_open():
		return
	if player.controls_locked and not panel.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if key == KEY_B:
			if panel.visible or preview:
				close()
			elif not player.controls_locked:
				_menu()
				panel.catalog(bag)
		elif key == KEY_ESCAPE and (panel.visible or preview):
			close()
		elif panel.visible:
			if key == KEY_E:
				close()
			else:
				return
		elif preview:
			match key:
				KEY_Q, KEY_R:
					yaw = wrapf(yaw + deg_to_rad(15 if key == KEY_R else -15), -PI, PI)
				KEY_C:
					snapping = not snapping
				KEY_E, KEY_F:
					pass
				_:
					return
		elif key == KEY_X and is_instance_valid(target) and not target.complete() and aimed() == target:
			var error := target.cancel(bag)
			if error.is_empty():
				dirty = true
				holding = null
			else:
				interaction.show_message(error)
		elif event.is_action_pressed("trunk_interact") and not event.shift_pressed:
			if outfitting.start_delivery():
				get_viewport().set_input_as_handled()
				return
			var site := aimed()
			if site == null or (site.complete() and site.kind == Piece.WALL):
				return
			use(site)
		else:
			return
	elif event.is_action_released("trunk_interact"):
		holding = null
		if outfitting.delivering:
			dirty = true
		outfitting.delivering = false
		return
	elif preview and event.is_action_pressed("weapon_fire"):
		requested = true
	else:
		return
	get_viewport().set_input_as_handled()


func _menu() -> void:
	holding = null
	player.controls_locked = true
	equipment.set_building(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	prompt.hide()


func begin(kind: int) -> void:
	panel.hide()
	player.controls_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	equipment.set_building(true)
	yaw = snappedf(camera.global_rotation.y, PI / 2)
	preview = ConstructionSite.new()
	preview.setup(kind)
	preview.hide()
	add_child(preview)


func close() -> void:
	if preview:
		preview.queue_free()
		preview = null
	panel.hide()
	station = null
	vehicle = null
	holding = null
	requested = false
	player.controls_locked = false
	equipment.set_building(false)
	if player.active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	prompt.hide()


func _ray(distance: float) -> Dictionary:
	var origin := camera.global_position
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		origin, origin - camera.global_basis.z * distance, 1 | ConstructionSite.PLAN, [player.get_rid()]))


func aimed() -> ConstructionSite:
	var site := _ray(REACH).get("collider") as ConstructionSite
	return site if site and not site.is_queued_for_deletion() else null


func _physics_process(delta: float) -> void:
	outfitting.update_driver(delta)
	for pump in pumps:
		if pump.produce(delta):
			dirty = true
	last_save += delta
	retry_in -= delta
	if persistence and retry_in <= 0 and (dirty or (not pumps.is_empty() and last_save > 15)):
		save()
	if not player.active or equipment.is_shop_open() or equipment.is_trunk_open():
		if panel.visible or preview:
			close()
		holding = null
		prompt.hide()
		return
	if panel.visible:
		if station and aimed() != station:
			close()
		elif station and station.kind == Piece.SHOP and vehicle != bay_vehicle():
			refresh_garage()
		return
	if preview:
		update_preview()
		return
	if outfitting.update_on_foot(delta):
		holding = null
		target = null
		return
	target = aimed()
	if holding != target or not Input.is_action_pressed("trunk_interact"):
		holding = null
	if holding:
		elapsed += delta
		if elapsed >= DELIVERY_TIME:
			elapsed -= DELIVERY_TIME
			var problem := holding.contribute(bag)
			if not problem.is_empty():
				interaction.show_message(problem)
				holding = null
			else:
				dirty = true
				if holding.complete():
					if holding.kind == Piece.PUMP:
						pumps.append(holding)
					holding = null
	prompt.visible = target != null
	if target:
		if not target.complete() or target.kind != Piece.WALL:
			interaction.prompt_label.hide()
		prompt.text = describe(target)


func update_preview() -> void:
	var distance := 16.0 if preview.kind in [Piece.SHOP, Piece.PUMP] else 7.0
	var hit := _ray(distance)
	var point: Vector3 = hit.get("position", camera.global_position - camera.global_basis.z * distance)
	var anchor := hit.get("collider") as ConstructionSite
	var can_snap := snapping and preview.is_panel()
	var ground: bool = not hit.is_empty() and hit.collider.has_meta(TireSurface.SURFACE_KEY)
	if can_snap:
		if anchor and anchor.is_panel():
			var local := anchor.to_local(point)
			var end := anchor.to_global(Vector3(1.5 if local.x >= 0 else -1.5, 0, 0))
			var axis := Basis(Vector3.UP, yaw).x
			var sign_x := signf(axis.dot(camera.global_position - end))
			if absf(axis.dot(anchor.global_basis.x)) > 0.9:
				sign_x = signf(axis.dot(end - anchor.global_position))
			point = end + axis * sign_x * 1.5
			ground = true
		point = SitePlacement.snap(preview, point, yaw)
	preview.global_transform = Transform3D(Basis(Vector3.UP, yaw), point)
	preview.show()
	valid = ground and placement.terrain(preview, point, yaw)
	preview.material.albedo_color = Color(0.26, 1, 0.42, 0.48) if valid else Color(1, 0.16, 0.09, 0.46)
	prompt.show()
	var snap_hint := "    C  Snap %s" % ("on" if snapping else "off") if preview.is_panel() else ""
	prompt.text = "%s   ·   %d Metal Scrap\nQ / R  Rotate%s    Esc  Cancel\n%s" % [
		ConstructionSite.NAMES[preview.kind], ConstructionSite.COST[preview.kind], snap_hint,
		"Left click  Place plan" if valid else "Needs clear, level ground"]
	if requested and valid:
		preview.reserve()
		preview = null
		dirty = true
		close()
	requested = false


func describe(site: ConstructionSite) -> String:
	var title: String = ConstructionSite.NAMES[site.kind]
	if not site.complete():
		return "%s   ·   %d / %d Metal Scrap   ·   Carrying %d\nHold E  Deliver    X  Cancel and refund" % [
			title, site.paid, ConstructionSite.COST[site.kind], bag.count_of(ConstructionSite.SCRAP)]
	match site.kind:
		Piece.PUMP:
			return "Oil Pump   ·   %d / %d   ·   %s\nE  Collect Crude Oil" % [
				site.stored, ConstructionSite.CAPACITY, "Full" if site.stored >= ConstructionSite.CAPACITY else "Pumping"]
		Piece.DOOR:
			return "E  Close door" if site.opened else "E  Open door"
		Piece.WALL:
			return title
	return "E  Use " + title


func use(site: ConstructionSite) -> void:
	if not site.complete():
		holding = site
		elapsed = 0.0
		return
	match site.kind:
		Piece.DOOR:
			if site.toggle():
				dirty = true
			else:
				interaction.show_message("Wait for the doorway to clear")
		Piece.PUMP:
			interaction.show_message(site.collect(bag))
			dirty = true
		Piece.BENCH, Piece.SHOP:
			station = site
			_menu()
			if site.kind == Piece.BENCH:
				panel.workbench()
			else:
				refresh_garage()


func bay_vehicle() -> Node3D:
	var found: Node3D
	for child in get_parent().get_children():
		if child is RigidBody3D and VehiclePartsState.of(child) and station.contains_vehicle(child):
			if found:
				return null
			found = child
	return found


func refresh_garage(message := "") -> void:
	vehicle = bay_vehicle()
	panel.garage(vehicle, message)


func service(slot: StringName) -> void:
	# Validate again on every click, including ownership, engine and hood via the service.
	if not station or aimed() != station or not is_instance_valid(vehicle) or bay_vehicle() != vehicle:
		return
	var parts := VehiclePartsService.find(get_tree())
	var state := VehiclePartsState.of(vehicle)
	var peer := interaction.get_peer_id()
	if state.has_part(slot):
		refresh_garage(parts.remove_part(peer, bag, vehicle, slot))
		return
	for i in bag.slot_count:
		if bag.item_at(i) == state.get_slot(slot).item:
			refresh_garage(parts.install_part(peer, bag, vehicle, slot, i))
			return
	panel.notice.text = "Bring a " + state.get_slot(slot).get_display_name()


func save() -> void:
	var records := []
	for site in get_children():
		if site is ConstructionSite and site != preview and not site.is_queued_for_deletion():
			records.append([site.kind, site.transform, site.paid, site.opened, site.stored, site.seconds])
	var temp := save_path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file:
		file.store_var(records)
		file.store_var(outfitting.snapshot())
		file.flush()
		var result := file.get_error()
		file.close()
		if result == OK and DirAccess.rename_absolute(temp, save_path) == OK:
			dirty = false
			last_save = 0
			return
	if is_instance_valid(interaction) and is_inside_tree():
		interaction.show_message("Could not save construction")
	retry_in = 5.0
	dirty = true


func restore() -> void:
	if restored:
		return
	restored = true
	if not FileAccess.file_exists(save_path):
		return
	var file := FileAccess.open(save_path, FileAccess.READ)
	if not file:
		return
	var records = file.get_var(false)
	if not records is Array:
		return
	if file.get_position() < file.get_length():
		var mounts = file.get_var(false)
		if mounts is Dictionary:
			outfitting.restore(mounts)
	for record in records:
		if not record is Array or record.size() != 6 or not record[0] is int or record[0] < 0 or record[0] >= ConstructionSite.NAMES.size():
			continue
		if not record[1] is Transform3D or not record[1].is_finite() or not record[2] is int or record[2] < 0 or record[2] > ConstructionSite.COST[record[0]]:
			continue
		if not record[3] is bool or not record[4] is int or not record[5] is float or not is_finite(record[5]):
			continue
		var site := ConstructionSite.new()
		site.setup(record[0])
		site.transform = record[1]
		site.paid = record[2]
		site.opened = record[3]
		site.stored = clampi(record[4], 0, ConstructionSite.CAPACITY)
		site.seconds = clampf(record[5], 0, ConstructionSite.SECONDS_PER_UNIT)
		add_child(site)
		site.reserve()
		if site.kind == Piece.PUMP and site.complete():
			pumps.append(site)


func _exit_tree() -> void:
	if persistence and (dirty or not pumps.is_empty() or outfitting.pending_save or not outfitting.rigs.is_empty()):
		save()
