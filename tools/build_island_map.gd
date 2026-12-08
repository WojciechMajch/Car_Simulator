@tool
extends EditorScript
## Bakes the procedural island into a real, editable scene.
##
## The map generator builds the island from code. This script runs it once, in the
## editor, and saves the result as `res://scenes/island_map.tscn`, with every
## mesh, material and collision shape stored as an external resource in the folder
## next to it. `IslandWorld` loads that scene when it exists, so neither the editor
## nor the game has to generate anything any more.
##
## How to run it:
##   1. Open this file in the script editor.
##   2. File > Run (Ctrl + Shift + X).
##   3. The Output panel prints the saved paths. Close and reopen
##      `island_map.tscn` from the FileSystem dock to inspect the map.
##
## Rebuilding replaces the previous bake: close `island_map.tscn` first if it is
## open, so the editor is not holding the files being written.

const MAP_PATH := "res://scenes/island_map.tscn"
const RESOURCE_DIR := "res://scenes/island_map"

var _counters: Dictionary = {}


func _run() -> void:
	var root := Node3D.new()
	root.name = "IslandMap"

	var generator := IslandWorld.new()
	generator.name = "Generator"
	# Generate from the layout, do not load a previous bake.
	generator.generated_scene_path = ""
	# Bake the runtime map, with its distance culling and far mesh.
	generator.baking = true
	root.add_child(generator)
	generator.build()

	# Keep the generated systems, drop the node that made them.
	for child in generator.get_children():
		child.reparent(root, false)
	generator.free()

	DirAccess.make_dir_recursive_absolute(RESOURCE_DIR)
	_clear(RESOURCE_DIR)
	_counters.clear()
	_externalise(root)
	_assign_owners(root, root)

	var packed := PackedScene.new()
	var error := packed.pack(root)
	if error != OK:
		push_error("IslandBuilder: could not pack the map (%d)." % error)
		root.free()
		return

	error = ResourceSaver.save(packed, MAP_PATH)
	if error != OK:
		push_error("IslandBuilder: could not save %s (%d)." % [MAP_PATH, error])
		root.free()
		return

	print("[IslandBuilder] saved %s and %d external resources in %s" % [
		MAP_PATH, _counters.size(), RESOURCE_DIR
	])
	root.free()


## Writes the heavy resources to their own files. A terrain chunk embedded in the
## scene file would be tens of megabytes of text and would take minutes to load;
## as a `.res` beside it, the scene stays small and the meshes stay editable.
func _externalise(node: Node) -> void:
	if node is GeometryInstance3D:
		var geometry := node as GeometryInstance3D
		_store(geometry.material_override, "material")
		if geometry is MeshInstance3D:
			_store((geometry as MeshInstance3D).mesh, "mesh")
		elif geometry is MultiMeshInstance3D:
			_store((geometry as MultiMeshInstance3D).multimesh, "multimesh")
	if node is CollisionShape3D:
		_store((node as CollisionShape3D).shape, "shape")

	for child in node.get_children():
		_externalise(child)


func _store(resource: Resource, tag: String) -> void:
	if resource == null:
		return
	if not resource.resource_path.is_empty():
		return

	var index: int = _counters.get(tag, 0)
	_counters[tag] = index + 1
	var path := "%s/%s_%04d.res" % [RESOURCE_DIR, tag, index]
	var error := ResourceSaver.save(resource, path, ResourceSaver.FLAG_CHANGE_PATH)
	if error != OK:
		push_error("IslandBuilder: could not save %s (%d)." % [path, error])


func _assign_owners(root: Node, node: Node) -> void:
	for child in node.get_children():
		child.owner = root
		_assign_owners(root, child)


func _clear(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return

	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		var path := dir_path.path_join(entry)
		if dir.current_is_dir():
			_clear(path)
		else:
			DirAccess.remove_absolute(path)
		entry = dir.get_next()
	dir.list_dir_end()
