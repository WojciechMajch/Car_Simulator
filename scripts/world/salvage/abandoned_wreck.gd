@tool
class_name AbandonedWreck
extends StaticBody3D

const GROUP: StringName = &"abandoned_wrecks"

@export_range(0, 2) var body_profile: int = 0


func _ready() -> void:
	add_to_group(GROUP, true)
	if not has_node(^"Shell"):
		configure(0, 0, 0.0)


func configure(damage: int, paint: int, rust: float) -> void:
	var shell := MeshInstance3D.new()
	shell.name = "Shell"
	shell.mesh = SalvageMeshes.wreck(body_profile, damage, paint)
	shell.material_override = SalvageMeshes.material()
	shell.set_instance_shader_parameter(&"corrosion_seed", rust)
	shell.visibility_range_end = 950.0
	add_child(shell)
	var bounds: AABB = shell.get_aabb()
	_add_hull(Vector3(bounds.size.x * 0.93, 0.63, bounds.size.z * 0.99),
		Vector3(0, 0.58, bounds.get_center().z))
	var rear: float = [-1.25, -0.51, -1.32][body_profile]
	_add_hull(Vector3(bounds.size.x * 0.73, bounds.end.y - 0.88, 0.92 - rear),
		Vector3(0, (0.88 + bounds.end.y) * 0.5, (0.92 + rear) * 0.5))


func _add_hull(size: Vector3, center: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position = center
	add_child(collider)


func ground_offset(field: IslandHeightfield, at: Vector2, pose: Basis) -> float:
	var shell := get_node(^"Shell") as MeshInstance3D
	var vertices: PackedVector3Array = shell.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var support: float = -INF
	# Take the upper envelope of the terrain under the rotated shell.
	for vertex: Vector3 in vertices:
		var point: Vector3 = pose * vertex
		support = maxf(support, field.get_surface_height(at.x + point.x, at.y + point.z) - point.y)
	return support
