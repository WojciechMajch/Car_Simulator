class_name PairedWheelMeshes
extends RefCounted
## The Sedan export stores both sides of each axle in the same mesh surfaces.
## Split triangle indices once on load and keep the original vertices and materials.


static func build(root: Node3D, source: Node3D, pivots: Array[Vector3]) -> Array[Node3D]:
	var wheels: Array[Node3D] = []
	for pivot: Vector3 in pivots:
		var wheel := Node3D.new()
		wheel.position = pivot
		root.add_child(wheel)
		wheels.append(wheel)

	var axle_midpoint: float = (pivots[0].z + pivots[2].z) * 0.5
	for child: Node in source.find_children("*", "MeshInstance3D", true, false):
		var original := child as MeshInstance3D
		if original.mesh == null:
			continue

		var pose: Transform3D = root.global_transform.affine_inverse() * original.global_transform
		var pair: Array[ArrayMesh] = [ArrayMesh.new(), ArrayMesh.new()]
		for surface in original.mesh.get_surface_count():
			var arrays: Array = original.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var source_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var sides: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
			var count: int = vertices.size() if source_indices.is_empty() else source_indices.size()
			for i in range(0, count - 2, 3):
				var a: int = i if source_indices.is_empty() else source_indices[i]
				var b: int = i + 1 if source_indices.is_empty() else source_indices[i + 1]
				var c: int = i + 2 if source_indices.is_empty() else source_indices[i + 2]
				var center: Vector3 = pose * ((vertices[a] + vertices[b] + vertices[c]) / 3.0)
				var side: int = 0 if center.x < 0.0 else 1
				sides[side].append(a)
				sides[side].append(b)
				sides[side].append(c)
			for side in pair.size():
				if sides[side].is_empty():
					continue

				arrays[Mesh.ARRAY_INDEX] = sides[side]
				var mesh: ArrayMesh = pair[side]
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				mesh.surface_set_material(mesh.get_surface_count() - 1, original.get_active_material(surface))

		var center: Vector3 = pose * original.mesh.get_aabb().get_center()
		var axle: int = 0 if center.z < axle_midpoint else 2
		for side in pair.size():
			if pair[side].get_surface_count() == 0:
				continue

			var parent: Node3D = wheels[axle + side]
			var instance := MeshInstance3D.new()
			instance.mesh = pair[side]
			parent.add_child(instance)
			instance.transform = Transform3D(pose.basis, pose.origin - parent.position)
		original.hide()

	return wheels
