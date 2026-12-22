extends SceneTree
## Load time and FPS of island.tscn from three fixed views (spawn, junkyard,
## open desert), for before/after comparisons of art changes.
## Run windowed: godot --path . --resolution 1280x720 -s tools/measure_perf.gd

const FRAMES := 300

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var started := Time.get_ticks_msec()
	var scene := (load("res://island.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await process_frame
	var loaded := Time.get_ticks_msec() - started
	for i in 60:
		await process_frame
	scene.get_node(^"PlayerCamera").set_process(false)
	var cam := Camera3D.new()
	cam.fov = 70
	scene.add_child(cam)
	var yard: Junkyard
	for node: Junkyard in get_nodes_in_group(Junkyard.GROUP):
		if node.site_name == "Route 9 Auto Wreckers":
			yard = node
	var car := scene.get_node(^"Car") as Node3D
	var views := {
		"spawn": [car.global_position + Vector3(-8, 4, 10), car.global_position],
		"junkyard": [yard.to_global(Vector3(45, 12, 30)), yard.to_global(Vector3(-10, 2, 0))],
		"desert": [Vector3(0, 220, 2400), Vector3(0, 0, 0)],
	}
	var report := "load_ms=%d" % loaded
	for view: String in views:
		cam.global_position = views[view][0]
		cam.look_at(views[view][1])
		for f in 30:
			cam.make_current()
			await process_frame
		var t0 := Time.get_ticks_usec()
		for f in FRAMES:
			cam.make_current()
			await process_frame
		report += " %s_fps=%.1f" % [view, FRAMES / ((Time.get_ticks_usec() - t0) / 1e6)]
	print("[perf] ", report)
	quit()
