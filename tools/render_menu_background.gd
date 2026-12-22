extends SceneTree
## Photographs the island for the main menu: resources/ui/main_menu_background.png.
## Run it again when the map or the car changes. Needs a display:
## godot --path . --fixed-fps 60 --quit-after 400 -s tools/render_menu_background.gd

const OUT := "res://resources/ui/main_menu_background.png"


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(2560, 1440)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_4X
	root.add_child(view)
	var scene := (load("res://island.tscn") as PackedScene).instantiate()
	(scene.get_node(^"Construction") as Construction).persistence = false
	view.add_child(scene)
	var controls: ControlsPanel = (scene.get_node(^"VehicleInteraction") as VehicleInteraction).controls_panel
	controls.save_path = ""
	for i in 90:
		await process_frame

	var car := scene.get_node(^"Car") as RigidBody3D
	for other: Node in scene.get_children():
		if other is RigidBody3D and other != car:
			(other as Node3D).hide()
	(scene.get_node(^"Player") as Node3D).hide()
	for layer: Node in scene.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).hide()
	# An open stretch of highway: the car from behind, the road to the horizon.
	var points: PackedVector3Array = (scene.get_node(^"IslandWorld") as IslandWorld)._highway_points()
	var index := int(0.3 * points.size())
	var ahead := (points[index + 2] - points[index - 2]).normalized()
	var side := ahead.cross(Vector3.UP).normalized()
	car.global_transform = Transform3D(Basis(Vector3.UP, atan2(-ahead.x, -ahead.z)), points[index] - Vector3.UP * 1.9)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	var sun := scene.get_node(^"DirectionalLight3D") as DirectionalLight3D
	sun.look_at_from_position(Vector3.ZERO, ahead * 0.35 + side * 0.85 - Vector3.UP * 0.33)
	sun.light_color = Color("ffcf9c")
	sun.light_energy = 1.6
	var camera := Camera3D.new()
	camera.fov = 48.0
	camera.far = 6000.0
	scene.add_child(camera)
	camera.global_position = points[index] - ahead * 8.0 - side * 3.0 + Vector3.UP * 1.7
	camera.look_at(camera.global_position + ahead + Vector3.UP * 0.03)
	for i in 60:
		camera.make_current()
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	print("render_menu_background: ", error_string(image.save_png(ProjectSettings.globalize_path(OUT))))
	quit()
