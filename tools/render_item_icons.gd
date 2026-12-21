extends SceneTree
## Renders inventory icons from the items' actual 3D models.
##
## Run with a display (not --headless, the renderer is needed):
##   godot --path . --script tools/render_item_icons.gd
## then `godot --headless --path . --import` once so new PNGs are imported.
##
## Every entry renders the same model the game shows for the item: the item's
## first-person view scene, its glTF model (`metadata/model` on the item
## resource), or its procedural world mesh. The lighting matches the
## first-person item view in PlayerEquipment, so icon and held item read alike.

const OUTPUT_DIR: String = "res://resources/items/icons/"
const RENDER_SIZE: int = 512
const ICON_SIZE: int = 128
## Fraction of the icon the model fills along its longer side.
const FILL: float = 0.84
const RIM_COLOR := Color(0.9, 0.85, 0.74, 0.55)
const RIM_OFFSETS: Array[Vector2i] = [
	Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2),
	Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1),
	Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1),
]

## Item resource -> how to get its model. "view" uses `view_scene`, "model"
## the glTF in `metadata/model`, "scrap" the procedural metal scrap mesh.
const ITEMS: Dictionary = {
	"res://resources/items/revolver.tres": "view",
	"res://resources/items/jerry_can.tres": "view",
	"res://resources/items/metal_scrap.tres": "scrap",
	"res://resources/items/parts/spark_plug.tres": "model",
	"res://resources/items/parts/cable.tres": "model",
	"res://resources/items/parts/oil_filter.tres": "model",
	"res://resources/items/parts/air_filter.tres": "model",
	"res://resources/items/parts/fuel_injector.tres": "model",
	"res://resources/items/parts/ignition_coil.tres": "model",
	"res://resources/items/parts/piston.tres": "model",
	"res://resources/items/parts/battery.tres": "model",
	"res://resources/items/parts/radiator.tres": "model",
	"res://resources/items/engines/engine_i3.tres": "model",
	"res://resources/items/engines/engine_i4.tres": "model",
	"res://resources/items/engines/engine_i6.tres": "model",
	"res://resources/items/engines/engine_v6.tres": "model",
	"res://resources/items/engines/engine_v8.tres": "model",
}

var _viewport: SubViewport
var _camera: Camera3D
var _stage: Node3D


func _initialize() -> void:
	_build_studio()
	_render_all.call_deferred()


func _render_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var written: int = 0
	for path: String in ITEMS:
		var item := load(path) as ItemDefinition
		var model: Node3D = _make_model(item, String(ITEMS[path]))
		if model == null:
			printerr("render_item_icons: no model for ", path)
			continue
		var target: String = OUTPUT_DIR + path.get_file().get_basename() + ".png"
		if await _render(model, target):
			written += 1
			print("render_item_icons: ", item.item_name, " -> ", target)
	print("render_item_icons: wrote %d of %d icons" % [written, ITEMS.size()])
	quit(0 if written == ITEMS.size() else 1)


func _make_model(item: ItemDefinition, source: String) -> Node3D:
	match source:
		"view":
			return item.view_scene.instantiate() as Node3D if item.view_scene != null else null
		"model":
			var model_path: String = String(item.get_meta(&"model", ""))
			var scene := load(model_path) as PackedScene if not model_path.is_empty() else null
			return scene.instantiate() as Node3D if scene != null else null
		"scrap":
			var mesh := MeshInstance3D.new()
			mesh.mesh = SalvageMeshes.scrap(0)
			mesh.material_override = SalvageMeshes.material()
			return mesh
	return null


func _render(model: Node3D, target: String) -> bool:
	_stage.add_child(model)
	# Procedural views build their meshes in _ready and noise textures bake
	# on a thread, so give them a few frames.
	for i in 8:
		await process_frame
	_strip_view_extras(model)
	var bounds: AABB = _bounds(model)
	if bounds.size == Vector3.ZERO:
		model.queue_free()
		return false
	# Turn the longest side across the picture, then a three-quarter view.
	var turn := Basis.IDENTITY
	if bounds.size.z > bounds.size.x * 1.15:
		turn = Basis(Vector3.UP, PI * 0.5)
	model.transform = Transform3D(turn, Vector3.ZERO)
	bounds = _bounds(model)
	model.position = -bounds.get_center()
	_stage.basis = Basis.from_euler(Vector3(deg_to_rad(24.0), deg_to_rad(-32.0), 0.0))
	await process_frame
	_frame(_bounds(model))
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = _viewport.get_texture().get_image()
	image.resize(ICON_SIZE, ICON_SIZE, Image.INTERPOLATE_LANCZOS)
	_add_rim(image)
	var error: Error = image.save_png(ProjectSettings.globalize_path(target))
	_stage.remove_child(model)
	model.queue_free()
	return error == OK


## A faint light rim around the silhouette, so dark and thin parts (ignition
## coil, cable) stay readable on the dark inventory slots.
func _add_rim(image: Image) -> void:
	var source: Image = image.duplicate()
	var size: Vector2i = image.get_size()
	for y in size.y:
		for x in size.x:
			var alpha: float = source.get_pixel(x, y).a
			if alpha >= 0.99:
				continue
			var near: float = 0.0
			for offset: Vector2i in RIM_OFFSETS:
				var at := Vector2i(x, y) + offset
				if at.x >= 0 and at.y >= 0 and at.x < size.x and at.y < size.y:
					near = maxf(near, source.get_pixelv(at).a)
			var rim := Color(RIM_COLOR, RIM_COLOR.a * near * (1.0 - alpha))
			image.set_pixel(x, y, rim.blend(source.get_pixel(x, y)) if alpha > 0.0 else rim)


## Fits the orthographic camera around the model's bounds (in stage space)
## as seen through the turned stage.
func _frame(stage_bounds: AABB) -> void:
	var basis: Basis = _camera.global_basis
	var extent := Vector2.ZERO
	var center: Vector3 = _stage.global_transform * stage_bounds.get_center()
	for i in 8:
		var corner: Vector3 = _stage.global_transform * stage_bounds.get_endpoint(i) - center
		extent.x = maxf(extent.x, absf(corner.dot(basis.x)))
		extent.y = maxf(extent.y, absf(corner.dot(basis.y)))
	_camera.size = maxf(extent.x, extent.y) * 2.0 / FILL
	_camera.global_position = center + basis.z * 20.0


## The first-person views carry hands, sleeves, muzzle flash and text that
## are not part of the item.
func _strip_view_extras(model: Node3D) -> void:
	var view := model as RevolverView
	if view != null:
		var hidden: Array = [view.get(&"_skin"), view.get(&"_cloth")]
		for node: Node in view.find_children("*", "MeshInstance3D", true, false):
			if hidden.has((node as MeshInstance3D).material_override):
				(node as MeshInstance3D).hide()
		if view.flash != null:
			view.flash.hide()
	for node: Node in model.find_children("*", "Label3D", true, false):
		(node as Label3D).hide()
	for node: Node in model.find_children("*", "Light3D", true, false):
		(node as Light3D).hide()


func _bounds(model: Node3D) -> AABB:
	var result := AABB()
	var first: bool = true
	var reference: Transform3D = _stage.global_transform.affine_inverse()
	for node: Node in model.find_children("*", "VisualInstance3D", true, false) + [model]:
		var visual := node as VisualInstance3D
		if visual == null or not visual.is_visible_in_tree() or visual is Light3D or visual is Label3D:
			continue
		var box: AABB = (reference * visual.global_transform) * visual.get_aabb()
		if box.size == Vector3.ZERO:
			continue
		result = box if first else result.merge(box)
		first = false
	return result


## The same light rig as the first-person item view (PlayerEquipment).
func _build_studio() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(RENDER_SIZE, RENDER_SIZE)
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	_stage = Node3D.new()
	_viewport.add_child(_stage)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = 0.01
	_camera.far = 60.0
	_viewport.add_child(_camera)
	_camera.make_current()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.79, 0.85, 0.92)
	environment.ambient_light_energy = 0.72
	_camera.environment = environment
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, -32, 0)
	key.light_color = Color(1.0, 0.87, 0.71)
	key.light_energy = 1.3
	_viewport.add_child(key)
