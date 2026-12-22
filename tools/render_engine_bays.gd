extends SceneTree
## Renders every hooded car with its hood open, from the front and above, to
## docs/engine_swap/<car>.png, and from the side to <car>_side.png (and
## <car>_<type>.png for each other engine type that fits). Needs a display (not --headless):
##   godot --path . --resolution 960x640 -s tools/render_engine_bays.gd

const OUT_DIR := "res://docs/engine_swap/"
const CARS: Array[String] = ["billiard", "volkswerk_passant", "crawford_homestead", "kingsley_eldoro",
	"chevelle_impaler", "chevelle_outrider", "duke_contender", "rancher", "kingsley_boulevard"]
const ENGINES := {
	&"i3": "res://resources/items/engines/engine_i3.tres", &"i4": "res://resources/items/engines/engine_i4.tres",
	&"i6": "res://resources/items/engines/engine_i6.tres", &"v6": "res://resources/items/engines/engine_v6.tres",
	&"v8": "res://resources/items/engines/engine_v8.tres",
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var studio := Node3D.new()
	root.add_child(studio)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.55, 0.62, 0.68)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.85, 0.85, 0.85)
	environment.environment.ambient_light_energy = 0.7
	studio.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	sun.light_energy = 1.4
	studio.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 50.0
	studio.add_child(camera)
	camera.make_current()
	var only: String = OS.get_environment("CARS")
	for car: String in CARS:
		if not only.is_empty() and not only.split(",").has(car):
			continue
		var vehicle := (load("res://vehicles/%s.tscn" % car) as PackedScene).instantiate() as RigidBody3D
		vehicle.freeze = true
		studio.add_child(vehicle)
		await process_frame
		var hood := vehicle.get_node(^"Hood") as VehicleHood
		hood.toggle()
		var bay := vehicle.find_child("EngineBay", true, false) as VehicleEngineBay
		var centre: Vector3 = bay.global_transform.origin
		var forward: Vector3 = (bay.get_parent() as Node3D).global_basis.x.normalized()
		camera.look_at_from_position(centre + forward * 2.6 + Vector3.UP * 2.3, centre, Vector3.UP)
		for i in 40:
			await process_frame
		_save("%s%s.png" % [OUT_DIR, car])
		var side: Vector3 = (bay.get_parent() as Node3D).global_basis.z.normalized()
		camera.look_at_from_position(centre + side * 2.4 + forward * 0.4 + Vector3.UP * 1.5, centre, Vector3.UP)
		for i in 4:
			await process_frame
		_save("%s%s_side.png" % [OUT_DIR, car])
		camera.look_at_from_position(centre + forward * 2.6 + Vector3.UP * 2.3, centre, Vector3.UP)
		var mount := vehicle.find_child("EngineMount", true, false) as VehicleEngineMount
		var original: EngineDefinition = mount.engine_item
		for type: StringName in mount.fit.mounts:
			if type == original.engine_type:
				continue
			mount.install_engine(load(ENGINES[type]) as EngineDefinition)
			for i in 6:
				await process_frame
			_save("%s%s_%s.png" % [OUT_DIR, car, type])
		vehicle.queue_free()
		await process_frame
	quit()


func _save(path: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
