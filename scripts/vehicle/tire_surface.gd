class_name TireSurface
extends RefCounted

enum Kind { ASPHALT, DIRT, GRASS }

## Query-only surfaces mirror visual road ribbons without changing wheel support.
const QUERY_LAYER: int = 1 << 19
const SURFACE_KEY: StringName = &"tire_surface"


static func add_proxy(parent: Node3D, shape: Shape3D, kind: Kind) -> void:
	if shape == null:
		return

	var mesh_shape := shape as ConcavePolygonShape3D
	if mesh_shape != null:
		mesh_shape.backface_collision = true

	var proxy := StaticBody3D.new()
	proxy.collision_layer = QUERY_LAYER
	proxy.collision_mask = 0
	proxy.set_meta(SURFACE_KEY, kind)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	proxy.add_child(collider)
	parent.add_child(proxy)
