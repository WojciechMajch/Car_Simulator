class_name ConstructionPanel
extends CenterContainer

signal selected(index: int)
signal dismissed
signal attachments_requested
signal mount_requested(id: int)
signal return_requested
signal service_requested(slot: StringName)

var rows := VBoxContainer.new()
var title := Label.new()
var status := Label.new()
var notice := Label.new()
var frame := PanelContainer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(frame)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("161918fa")
	style.border_color = Color("a58661")
	style.set_border_width_all(2)
	style.set_content_margin_all(15)
	frame.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	frame.add_child(column)
	column.add_theme_constant_override("separation", 9)
	column.add_child(title)
	title.add_theme_color_override("font_color", Color("e0b17c"))
	title.add_theme_font_size_override("font_size", 22)
	column.add_child(status)
	var scroll := ScrollContainer.new()
	column.add_child(scroll)
	scroll.custom_minimum_size = Vector2(498, 340)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(rows)
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_child(notice)
	notice.add_theme_color_override("font_color", Color("e1d7bc"))
	var close := _button("Close    [Esc]")
	column.add_child(close)
	close.pressed.connect(dismissed.emit)
	resized.connect(func():
		scroll.custom_minimum_size = Vector2(minf(498, size.x - 42), clampf(size.y - 202, 74, 340)))
	hide()


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 42
	button.add_theme_font_size_override("font_size", 15)
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("262923") if state == "normal" else Color("42392c")
		style.border_color = Color("737366") if state == "normal" else Color("e0b17c")
		style.set_border_width_all(1)
		style.set_content_margin_all(7)
		button.add_theme_stylebox_override(state, style)
	return button


func reset(heading: String, hint: String) -> void:
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	title.text = heading
	status.text = hint
	notice.text = ""
	show()


func catalog(bag: PlayerInventory) -> void:
	reset("CONSTRUCTION", "Metal Scrap carried   %d" % bag.count_of(ConstructionSite.SCRAP))
	for i in ConstructionSite.NAMES.size():
		var label: String = ConstructionSite.NAMES[i]
		var button := _button("  %s    ·    %d Metal Scrap\n  %s" % [label, ConstructionSite.COST[i], ConstructionSite.DESCRIPTIONS[i]])
		button.icon = load("res://resources/building/%s.svg" % label.to_snake_case())
		button.pressed.connect(selected.emit.bind(i))
		rows.add_child(button)
	notice.text = "Place a plan for free. Hold E at the site to deliver scrap."


func workbench() -> void:
	reset("WORKBENCH   /   CRAFTING", "Available recipes")
	var empty := Label.new()
	empty.text = "No recipes available"
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.custom_minimum_size.y = 120
	rows.add_child(empty)


func garage(car: Node3D, message: String) -> void:
	reset("WORKSHOP   /   VEHICLE PARTS", "Drive one vehicle fully into the bay.")
	if car == null:
		notice.text = message
		return
	status.text = "%s   ·   Stop engine and open hood to service" % car.name
	var mounts := _button("Vehicle attachments   ›")
	mounts.pressed.connect(attachments_requested.emit)
	rows.add_child(mounts)
	var state := VehiclePartsState.of(car)
	for slot in state.get_slots():
		var fitted := state.has_part(slot.id)
		var action := "Remove   %d%%" % roundi(state.get_condition(slot.id)) if fitted else "Install from inventory"
		var button := _button("%s    ·    %s" % [slot.get_display_name(), action])
		button.pressed.connect(service_requested.emit.bind(slot.id))
		rows.add_child(button)
	notice.text = message


func attachments(rig: VehicleAttachments) -> void:
	reset("WORKSHOP   /   ATTACHMENTS", "Parked   ·   %s" % rig.car.name)
	var titles := ["Armor Plates", "Mounted Flamethrower", "Explosive Spears", "Front Ram"]
	var ids := [0, VehicleAttachments.Mount.BURNER, VehicleAttachments.Mount.RACK, VehicleAttachments.Mount.RAM]
	var detail := ["Only missing plates   ·   %d / 6 fitted" % rig.armor.size(), "Fill with a Jerry Can after assembly",
		"Rack includes five spears", "Extra knockback at speed"]
	for i in ids.size():
		var id: int = ids[i]
		var unavailable := rig.models.has(id)
		if i == 0:
			unavailable = true
			for plate in VehicleAttachments.Mount.BURNER:
				if not rig.models.has(plate):
					unavailable = false
		elif i == 2 and rig.fitted(id):
			id = VehicleAttachments.Mount.RELOAD
			detail[i] = "Build one replacement   ·   %d / 5 loaded" % rig.spears.size()
			unavailable = rig.models.has(id) or rig.spears.size() == VehicleAttachments.MAX_SPEARS
		var price := "%d Metal Scrap%s" % [rig.cost(id), " per plate" if i == 0 else ""]
		var button := _button("%s   ·   %s\n%s" % [titles[i], price, detail[i]])
		button.icon = load("res://resources/building/%s.svg" % titles[i].to_snake_case())
		button.disabled = unavailable
		button.pressed.connect(mount_requested.emit.bind(id))
		rows.add_child(button)
	var back := _button("‹   Vehicle parts")
	back.pressed.connect(return_requested.emit)
	rows.add_child(back)
	notice.text = "Hold E nearby to build. Moving cancels unfinished work."
