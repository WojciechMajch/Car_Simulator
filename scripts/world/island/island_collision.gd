class_name IslandCollision
extends RefCounted
## Turns the triangles of a mesh, drawn once or at many transforms, into a single
## collision shape.
##
## Most of the island's props are drawn with `MultiMesh`, and a `MultiMesh` is
## invisible to the physics engine: nothing in the scene tree says where its
## instances are. Rather than one `CollisionShape3D` per boulder or rail, this
## merges the triangles that are actually on screen into one concave shape, so
## the collision follows the visible geometry and still costs a handful of
## bodies instead of thousands of shapes.


## The mesh's triangles, transformed into the parent's space.
static func mesh_triangles(mesh: Mesh, xform: Transform3D) -> PackedVector3Array:
	var triangles := PackedVector3Array()
	if mesh == null:
		return triangles

	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		if arrays.is_empty():
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		# Meshes built with SurfaceTool and never indexed carry no index array.
		var indices := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			indices = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			for vertex in vertices:
				triangles.append(xform * vertex)
		else:
			for index in indices:
				triangles.append(xform * vertices[index])

	return triangles


## The mesh's triangles for every transform, merged into one list.
static func instance_triangles(
	mesh: Mesh,
	transforms: Array[Transform3D]
) -> PackedVector3Array:
	var triangles := PackedVector3Array()
	if mesh == null:
		return triangles

	for xform in transforms:
		triangles.append_array(mesh_triangles(mesh, xform))

	return triangles


## One static body holding one concave shape made of `triangles`, added to
## `parent` in the parent's space.
static func add_trimesh(
	parent: Node3D,
	node_name: String,
	triangles: PackedVector3Array
) -> StaticBody3D:
	if triangles.is_empty() or triangles.size() % 3 != 0:
		return null

	var body := StaticBody3D.new()
	body.name = node_name

	var shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(triangles)
	shape.shape = concave
	body.add_child(shape)
	parent.add_child(body)

	return body
